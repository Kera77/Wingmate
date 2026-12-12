#!/usr/bin/env python3
"""Builds and signs Wingmate/Resources/Wingmate Checkboxes.shortcut, the helper that reads and writes
Apple Notes checkboxes (spec J-31). A changed helper needs a new name here and in NotesCheckboxHelper.name:
the installed one stays, and two of one name cannot be told apart."""
import os, plistlib, subprocess, sys, tempfile, uuid
def U(): return str(uuid.uuid4()).upper()
def agg(p): return [{'Type':'WFPropertyVariableAggrandizement','PropertyName':p[0],'PropertyUserInfo':{'WFLinkEntityContentPropertyUserInfoPropertyIdentifier':p[1]}}]
def out(u,n,prop=None):
    v={'Type':'ActionOutput','OutputUUID':u,'OutputName':n}
    if prop: v['Aggrandizements']=agg(prop)
    return v
def att(v): return {'Value':v,'WFSerializationType':'WFTextTokenAttachment'}
def text(parts):
    s='';a={}
    for p in parts:
        if isinstance(p,dict): a['{%d, 1}'%len(s)]=p; s+='￼'
        else: s+=p
    return {'Value':{'string':s,'attachmentsByRange':a},'WFSerializationType':'WFTextTokenString'}
def notes(i,**p):
    p['AppIntentDescriptor']={'TeamIdentifier':'0000000000','BundleIdentifier':'com.apple.mobilenotes','Name':'Notes','AppIntentIdentifier':i}
    return act('com.apple.mobilenotes.'+i,**p)
def act(i,**p):
    p.setdefault('UUID',U()); return {'WFWorkflowActionIdentifier':i,'WFWorkflowActionParameters':p}
def save(name,actions):
    d={'WFWorkflowMinimumClientVersion':900,'WFWorkflowMinimumClientVersionString':'900','WFWorkflowClientVersion':'5022.0.12',
     'WFWorkflowIcon':{'WFWorkflowIconStartColor':4282601983,'WFWorkflowIconGlyphNumber':59511},
     'WFWorkflowImportQuestions':[],'WFWorkflowTypes':[],'WFWorkflowInputContentItemClasses':['WFStringContentItem'],
     'WFWorkflowOutputContentItemClasses':[],'WFWorkflowHasShortcutInputVariables':True,'WFWorkflowActions':actions}
    target=os.path.join(os.path.dirname(__file__),'..','Wingmate','Resources',name+'.shortcut')
    with tempfile.NamedTemporaryFile(suffix='.shortcut') as f:
        plistlib.dump(d,f,fmt=plistlib.FMT_BINARY); f.flush()
        subprocess.run(['shortcuts','sign','--mode','anyone','-i',f.name,'-o',target],check=True)
D=U();a=[act('is.workflow.actions.detect.dictionary',UUID=D,WFInput=att({'Type':'ExtensionInput'}))]
V={}
for k in ['op','name','text']:
    g=U();V[k]=U()
    a+=[act('is.workflow.actions.getvalueforkey',UUID=g,WFDictionaryKey=k,WFInput=att(out(D,'Dictionary'))),
        act('is.workflow.actions.gettext',UUID=V[k],WFTextActionText=text([out(g,'Dictionary Value')]))]
def v(k): return out(V[k],'Text')
def when(op,body):
    g=U()
    return [act('is.workflow.actions.conditional',GroupingIdentifier=g,WFControlFlowMode=0,WFCondition=4,WFConditionalActionString=op,WFInput={'Type':'Variable','Variable':att(v('op'))})]+body+[act('is.workflow.actions.conditional',GroupingIdentifier=g,WFControlFlowMode=2)]
def output(x): return act('is.workflow.actions.output',WFOutput=text(x))
def desc(i): return {'TeamIdentifier':'0000000000','BundleIdentifier':'com.apple.mobilenotes','Name':'Notes','AppIntentIdentifier':i}
def find():
    f=U()
    return f,act('is.workflow.actions.filter.notes',UUID=f,WFContentItemLimitEnabled=True,WFContentItemLimitNumber=1,
     AppIntentDescriptor=dict(desc('NoteEntity'),ActionRequiresAppInstallation=True),
     WFContentItemFilter={'Value':{'WFActionParameterFilterPrefix':1,'WFActionParameterFilterTemplates':[{'Operator':99,'Values':{'Unit':4,'String':text([v('name')])},'Removable':True,'Property':'Name'}],'WFContentPredicateBoundedDate':False},'WFSerializationType':'WFContentPredicateTableTemplate'})

def finder(limit):
    f,x=find(); p=x['WFWorkflowActionParameters']
    p['WFContentItemSortProperty']='Last Modified Date'; p['WFContentItemSortOrder']='Latest First'
    p['WFContentItemLimitNumber']=limit
    return f,x

def prop(p): return {'Type':'Variable','VariableName':'Repeat Item','Aggrandizements':agg(p)}
NAME=prop(('Name','name'));BODY=prop(('Body','content'))
def loop(src,body,r=None):
    g=U(); return [act('is.workflow.actions.repeat.each',GroupingIdentifier=g,WFControlFlowMode=0,WFInput=att(src))]+body+[act('is.workflow.actions.repeat.each',GroupingIdentifier=g,WFControlFlowMode=2,UUID=r or U())]
def iff(src,value,body):
    g=U(); return [act('is.workflow.actions.conditional',GroupingIdentifier=g,WFControlFlowMode=0,WFCondition=4,WFConditionalActionString=value,WFInput={'Type':'Variable','Variable':att(src)})]+body+[act('is.workflow.actions.conditional',GroupingIdentifier=g,WFControlFlowMode=2)]
f,x=finder(200);c=U();n1=U()
read=[x]+loop(out(f,'Note'),[act('is.workflow.actions.gettext',UUID=n1,WFTextActionText=text(['[',NAME,']']))]+
  iff(out(n1,'Text'),text(['[',v('name'),']']),[act('is.workflow.actions.gettext',UUID=c,WFTextActionText=text([BODY,'\n=====WINGMATE====='])),
   act('is.workflow.actions.appendvariable',WFVariableName='Bodies',WFInput=att(out(c,'Text')))]))
j=U()
read+=[act('is.workflow.actions.text.combine',UUID=j,text=att({'Type':'Variable','VariableName':'Bodies'}),WFTextSeparator='New Lines'),output([out(j,'Combined Text')])]
f2,y=finder(200);t1=U();p=U();pt=U()
write=[act('is.workflow.actions.getvalueforkey',UUID=p,WFDictionaryKey='parts',WFInput=att(out(D,'Dictionary'))),y]+loop(out(f2,'Note'),
 [act('is.workflow.actions.gettext',UUID=t1,WFTextActionText=text(['[',NAME,'|',BODY,']']))]+
 iff(out(t1,'Text'),text(['[',v('name'),'|]']),
  loop(out(p,'Dictionary Value'),[act('is.workflow.actions.gettext',UUID=pt,WFTextActionText=text([{'Type':'Variable','VariableName':'Repeat Item 2'}])),
   act('is.workflow.actions.appendnote',AppIntentDescriptor=desc('AppendToNoteLinkAction'),operation='append',WFInput=text([out(pt,'Text')]),WFNote=att({'Type':'Variable','VariableName':'Repeat Item'}),interpretAsMarkdown=True)])
  +[output(['written'])]))+[output(['no match'])]
save('Wingmate Checkboxes',a+when('read',read)+when('write',write))
