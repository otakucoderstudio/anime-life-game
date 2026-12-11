"""Scan a deliverable document for content that must not leave us.

Three classes, each matched on word boundaries so that 'transparent' does not
read as 'parent':
  A  words naming the structure of how our work is organised, or a person on
     either side of it
  B  first person about an instruction
  C  a clock time, which in this material is an internal message timestamp
"""
import re
A=r'\b(parent|parents|Akari|akari|her|hers|she|herself|him|his|he|main agent|the relay|relay|owner|owned by|approved|approval|sign-off|signed off|instructed|instruction from|asked me|told me|per the|per her|per his)\b'
B=r'(?<![A-Za-z])(I|we|us|our|ours|my|mine|myself|ourselves)(?![A-Za-z])'
C=r'(?<![0-9])\d{1,2}:\d{2}(:[0-9]{2})?(?![0-9])'
PAT={'A actor or structure':re.compile(A),
     'B first person':re.compile(B),
     'C clock time':re.compile(C)}
def hits(text):
    out=[]
    for cls,rx in PAT.items():
        for m in rx.finditer(text):
            out.append((cls,m.group(0),max(0,m.start()-45),text[max(0,m.start()-45):m.end()+45].replace('\n',' ')))
    return out
CLASSES=['A actor or structure','B first person','C clock time']
SKIP_KEYS={'gate_result'}
def walk(doc,path=''):
    if isinstance(doc,dict):
        for k,v in doc.items():
            if str(k) in SKIP_KEYS: continue
            yield from walk(v,path+'.'+str(k) if path else str(k))
    elif isinstance(doc,(list,tuple)):
        for i,v in enumerate(doc): yield from walk(v,path+'[%d]'%i)
    elif isinstance(doc,str):
        yield path,doc
def nfields(doc):
    return sum(1 for _ in walk(doc))
def scan(doc):
    found=[]
    for path,s in walk(doc):
        for cls,tok,_,ctx in hits(s):
            found.append(dict(field=path,cls=cls,token=tok,context=ctx))
    return found
