import zlib, struct, sys

def read_png(path):
    d = open(path,'rb').read()
    assert d[:8]==b'\x89PNG\r\n\x1a\n'
    i=8; idat=b''; w=h=bd=ct=None
    while i<len(d):
        ln=struct.unpack('>I',d[i:i+4])[0]; typ=d[i+4:i+8]; body=d[i+8:i+8+ln]; i+=12+ln
        if typ==b'IHDR':
            w,h,bd,ct,comp,filt,inter=struct.unpack('>IIBBBBB',body)
            assert bd==8 and inter==0, (bd,inter)
        elif typ==b'IDAT': idat+=body
        elif typ==b'IEND': break
    raw=zlib.decompress(idat)
    ch={0:1,2:3,3:1,4:2,6:4}[ct]
    stride=w*ch
    out=bytearray(h*stride); prev=bytearray(stride); p=0
    for y in range(h):
        f=raw[p]; p+=1
        line=bytearray(raw[p:p+stride]); p+=stride
        if f==1:
            for x in range(ch,stride): line[x]=(line[x]+line[x-ch])&0xFF
        elif f==2:
            for x in range(stride): line[x]=(line[x]+prev[x])&0xFF
        elif f==3:
            for x in range(stride):
                a=line[x-ch] if x>=ch else 0; line[x]=(line[x]+((a+prev[x])>>1))&0xFF
        elif f==4:
            for x in range(stride):
                a=line[x-ch] if x>=ch else 0; b=prev[x]; c=prev[x-ch] if x>=ch else 0
                pa=abs(b-c); pb=abs(a-c); pc=abs(a+b-2*c)
                pr=a if (pa<=pb and pa<=pc) else (b if pb<=pc else c)
                line[x]=(line[x]+pr)&0xFF
        out[y*stride:(y+1)*stride]=line; prev=line
    return w,h,ch,bytes(out)

def diff(a,b):
    w,h,ch,A=read_png(a); w2,h2,ch2,B=read_png(b)
    assert (w,h)==(w2,h2), ((w,h),(w2,h2))
    xs=[];ys=[];n=0
    rows={}
    for y in range(h):
        ro=y*w*ch; cnt=0
        for x in range(w):
            o=ro+x*ch
            if A[o:o+3]!=B[o:o+3]:
                n+=1; cnt+=1
                if not xs or x<xs[0]: xs=[x]+xs if xs else [x]
                ys.append(y)
        if cnt: rows[y]=cnt
    if n==0: return dict(total=w*h, changed=0, ratio=0.0, bbox=None, rows={})
    minx=min(xs); maxx=max(xs); miny=min(ys); maxy=max(ys)
    return dict(total=w*h, changed=n, ratio=n/(w*h), bbox=(minx,miny,maxx,maxy), rows=rows)

if __name__=='__main__':
    a,b=sys.argv[1],sys.argv[2]
    r=diff(a,b)
    print(f"  总像素 {r['total']:,}  变化 {r['changed']:,}  {r['ratio']*100:.4f}%")
    if r['bbox']:
        x0,y0,x1,y1=r['bbox']
        print(f"  bbox {x0},{y0} {x1-x0+1}x{y1-y0+1}（2x 像素；折 1x: {x0//2},{y0//2} {(x1-x0+1)//2}x{(y1-y0+1)//2}）")
        bands={}
        for y,c in r['rows'].items():
            bands.setdefault(y//40,c); bands[y//40]=bands.get(y//40,0)
        top=sorted(bands.items(), key=lambda kv:-kv[1])[:6]
        print("  变化最密的行带（2x 行区间 : 像素数）:")
        for k,v in top: print(f"    y {k*40}-{k*40+39}: {v}")
