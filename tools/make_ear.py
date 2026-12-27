"""Makes the speech model that hears what a child reads.

python3 tools/make_ear.py path/to/model.safetensors

The weights are https://huggingface.co/drivendata/pasketti-phonetic (revision
675dfe392a2af7050f1374eeab4458cb1f003b3e). Writes Meadow/Ear/Ear{A,B,C,D}.mlpackage:
the same network with 4-bit weights, in four parts so that each fits on GitHub.
Needs torch 2.7, transformers 4.57, coremltools 9 and safetensors.
"""
import pathlib,sys
import numpy as np
import coremltools as ct
from coremltools.optimize.coreml import OpPalettizerConfig,OptimizationConfig,palettize_weights
import torch
from torch import nn
import torch.nn.functional as F
from safetensors.torch import load_file
MAXT=400 # frames in 8 seconds
class LN(nn.Module):
    "LayerNorm on a scaled-down copy, so squares fit in half precision."
    def __init__(s,w,b,k): super().__init__(); s.w=nn.Parameter(w); s.b=nn.Parameter(b); s.k=k; s.e=max(1e-5*k*k,1e-7)
    def forward(s,x):
        x=x*s.k; x=x-x.mean(-1,keepdim=True)
        v=(x*x).mean(-1,keepdim=True)
        return x*torch.rsqrt(v+s.e)*s.w+s.b
class Layer(nn.Module):
    def __init__(s,W,p):
        super().__init__()
        L=lambda n:(lambda m:(setattr(m,'weight',nn.Parameter(W[p+n+'.weight'])),setattr(m,'bias',nn.Parameter(W[p+n+'.bias'])),m)[2])(nn.Linear(*W[p+n+'.weight'].shape[::-1]))
        s.q,s.k,s.v,s.o,s.g=[L('attention.'+n) for n in('q_proj','k_proj','v_proj','out_proj','gru_rel_pos_linear')]
        s.c=nn.Parameter(W[p+'attention.gru_rel_pos_const'])
        s.n1=LN(W[p+'layer_norm.weight'],W[p+'layer_norm.bias'],1/32); s.n2=LN(W[p+'final_layer_norm.weight'],W[p+'final_layer_norm.bias'],1/32)
        s.f1=L('feed_forward.intermediate_dense'); s.f2=L('feed_forward.output_dense')
    def forward(s,x,bias):
        h=s.n1(x)
        sp=lambda t:t.reshape(1,-1,16,64).transpose(1,2)
        g=s.g(sp(h)).reshape(1,16,-1,2,4).sum(-1)
        g=torch.sigmoid(g); a,b=g[...,:1],g[...,1:]
        gate=a*(b*s.c-1)+2
        q=sp(s.q(h))*0.125; k=sp(s.k(h))
        at=torch.softmax(torch.matmul(q,k.transpose(-1,-2))+gate*bias,-1)
        x=x+s.o(torch.matmul(at,sp(s.v(h))).transpose(1,2).reshape(1,-1,1024))
        return x+s.f2(F.gelu(s.f1(s.n2(x))))
class Net(nn.Module):
    def __init__(s,path):
        super().__init__(); W=load_file(path); w='wavlm.'
        s.convs=nn.ModuleList(); s.cn=nn.ModuleList(); s.st=[5,2,2,2,2,2,2]
        for i in range(7):
            q=f'{w}feature_extractor.conv_layers.{i}.'; k=W[q+'conv.weight']
            c=nn.Conv1d(k.shape[1],k.shape[0],k.shape[2],s.st[i],bias=False); c.weight=nn.Parameter(k); s.convs.append(c)
            s.cn.append(LN(W[q+'layer_norm.weight'],W[q+'layer_norm.bias'],1/4 if i else 1.))
        s.pn=LN(W[w+'feature_projection.layer_norm.weight'],W[w+'feature_projection.layer_norm.bias'],1.)
        k=W[w+'feature_projection.projection.weight']; s.pp=nn.Linear(k.shape[1],k.shape[0]); s.pp.weight=nn.Parameter(k); s.pp.bias=nn.Parameter(W[w+'feature_projection.projection.bias'])
        e=w+'encoder.pos_conv_embed.conv.'
        g=W.get(e+'parametrizations.weight.original0',W.get(e+'weight_g')); v=W.get(e+'parametrizations.weight.original1',W.get(e+'weight_v'))
        k=g*v/v.norm(dim=(0,1),keepdim=True)
        s.pos=nn.Conv1d(1024,1024,128,padding=64,groups=16); s.pos.weight=nn.Parameter(k); s.pos.bias=nn.Parameter(W[e+'bias'])
        s.layers=nn.ModuleList(Layer(W,f'{w}encoder.layers.{i}.') for i in range(24))
        s.last=LN(W[w+'encoder.layer_norm.weight'],W[w+'encoder.layer_norm.bias'],1/32)
        s.head=nn.Linear(1024,55); s.head.weight=nn.Parameter(W['lm_head.weight']); s.head.bias=nn.Parameter(W['lm_head.bias'])
        from transformers.models.wavlm.modeling_wavlm import WavLMAttention
        at=WavLMAttention(1024,16); at.rel_attn_embed.weight=nn.Parameter(W[w+'encoder.layers.0.attention.rel_attn_embed.weight'])
        s.register_buffer('bias',at.compute_bias(MAXT,MAXT).detach()[None].contiguous())
        s.eval()
    def front(s,x):
        x=x[:,None]
        for c,n in zip(s.convs,s.cn): x=F.gelu(n(c(x).transpose(1,2)).transpose(1,2))
        x=s.pp(s.pn(x.transpose(1,2)))
        p=s.pos(x.transpose(1,2))[...,:-1]
        return x+F.gelu(p).transpose(1,2)
    def forward(s,x):
        x=s.front(x); T=x.shape[1]; b=s.bias[:,:,:T,:T]
        for l in s.layers: x=l(x,b)
        return torch.log_softmax(s.head(s.last(x)),-1)
class Part(nn.Module):
    def __init__(s,net,i,tab,idx):
        super().__init__(); s.i=i; s.layers=nn.ModuleList(net.layers[i*6:i*6+6])
        if i==0: s.convs,s.cn,s.st,s.pn,s.pp,s.pos=net.convs,net.cn,net.st,net.pn,net.pp,net.pos
        if i==3: s.last,s.head=net.last,net.head
        s.register_buffer('tab',tab.clone().contiguous()); s.register_buffer('idx',idx.to(torch.int32))
    def forward(s,x):
        if s.i==0: x=Net.front(s,x)
        T=x.shape[1]
        b=torch.index_select(s.tab,1,s.idx[:T,:T].reshape(-1)).reshape(1,16,T,T)
        for l in s.layers: x=l(x,b)
        return torch.log_softmax(s.head(s.last(x)),-1) if s.i==3 else x

def main(weights):
    n=Net(weights); out=pathlib.Path(__file__).parent.parent/"Meadow/Ear"; out.mkdir(exist_ok=True)
    # The position bias depends only on the distance between two frames.
    tab=torch.stack([n.bias[0,:,max(0,-d),max(0,d)] for d in range(-(MAXT-1),MAXT)],1)
    idx=(torch.arange(MAXT)[None]-torch.arange(MAXT)[:,None])+MAXT-1
    x=torch.randn(1,32000)
    for i in range(4):
        p=Part(n,i,tab,idx).eval()
        with torch.no_grad(): traced=torch.jit.trace(p,x); y=p(x)
        shapes=[[1,k] for k in(32000,64000,128000)] if i==0 else [[1,k,1024] for k in(99,199,399)]
        m=ct.convert(traced,inputs=[ct.TensorType(name="x",shape=ct.EnumeratedShapes(shapes=shapes,default=shapes[0]),dtype=np.float32)],
            outputs=[ct.TensorType(name="y",dtype=np.float32)],minimum_deployment_target=ct.target.iOS17,compute_precision=ct.precision.FLOAT16)
        m=palettize_weights(m,OptimizationConfig(global_config=OpPalettizerConfig(mode="kmeans",nbits=4,weight_threshold=20000)))
        m.short_description=f"Children's phonetic speech model (pasketti-phonetic by DrivenData, changed), part {i+1} of 4"
        m.license="BigCode OpenRAIL-M v1"
        m.save(str(out/f"Ear{'ABCD'[i]}.mlpackage")); x=y

if __name__=="__main__": main(sys.argv[1])
