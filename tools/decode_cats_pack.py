import sys, gzip, os, struct
data = open('pack/pack.cats','rb').read()
assert data[:4]==b'CATS'
pos = 4
ver = data[pos]; pos+=1
print('ver',ver)
def u8():
    global pos
    v=data[pos]; pos+=1; return v
def varint():
    global pos
    r=0;s=0
    while True:
        b=data[pos]; pos+=1
        r|=(b&0x7f)<<s
        if not b&0x80: break
        s+=7
    return r
def u32():
    global pos
    v=struct.unpack('>I',data[pos:pos+4])[0]; pos+=4; return v
files=[]
def read_children(path, count):
    for _ in range(count):
        t=u8()
        l=u8()
        name=data[pos:pos+l].decode(); 
        globals()['pos']+=l
        if t==1:
            hi=u8()
            c=(hi<<8)|u8()
            read_children(path+[name], c)
        elif t==0:
            off=u32(); size=u32(); m=u8()
            assert m==0xfe,(hex(m),pos,name)
            files.append(('/'.join(path+[name]),off,size))
        else:
            raise Exception('type %d at %d'%(t,pos))
u8()  # 00
cnt=u8()
print('root count',cnt)
read_children([],cnt)

first=data.find(b'\x1f\x8b\x08')
while pos<first:
    read_children([],1)
print('tree end',pos,first,'files',len(files))

base=pos
print(data[base:base+4].hex())
import collections
out='cats_out'
n=0
for p,off,size in files:
    blob=data[base+off:base+off+size]
    try:
        raw=gzip.decompress(blob)
    except Exception as e:
        continue
    fp=os.path.join(out,p)
    os.makedirs(os.path.dirname(fp),exist_ok=True)
    open(fp,'wb').write(raw); n+=1
print('wrote',n)
