Class {
	#name : 'FBSubFlowNode',
	#superclass : 'FBNode',
	#instVars : [
		'subFlow',
		'maxDepth'
	],
	#category : 'FluxBase-Core',
	#package : 'FluxBase-Core'
}

{ #category : 'instance creation' }
FBSubFlowNode class >> typeName [
    ^ #subFlow
]

{ #category : 'accessing' }
FBSubFlowNode >> defaultBehaviorClass [
    ^ FBSubFlowBehavior
]

{ #category : 'accessing' }
FBSubFlowNode >> maxDepth [
    ^ maxDepth ifNil: [ FBScope defaultMaxDepth ]
]

{ #category : 'accessing' }
FBSubFlowNode >> maxDepth: anInteger [
    maxDepth := anInteger.
    self reportSettingChange
]

{ #category : 'accessing' }
FBSubFlowNode >> subFlow [
    ^ subFlow
]

{ #category : 'accessing' }
FBSubFlowNode >> subFlow: aFlowOrWorkflow [
    "what I call: an FBFlow, or an FBWorkflow to run each call on its current version"
    aFlowOrWorkflow validateAsSubFlow.
    subFlow := aFlowOrWorkflow.
    self reportSettingChange
]

{ #category : 'testing' }
FBSubFlowNode >> opensCallScope [
	^ true
]

{ #category : 'testing' }
FBSubFlowNode >> parksOnEntry [
	"a call may take part in a deferred choice: its child usually waits - at a form, a
	remote flow - and a child that runs through decides the choice as it finishes
	(FBSubFlowExecutor>>finish), the way a condition that holds at once does"
	^ true
]
