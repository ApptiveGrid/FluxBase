"
A version of the flow of an FBWorkflow: a number (1, 2, 3, ...), the time it was made, the version before it (nil for the first) and its flow, a copy of the graph of the draft of the workflow. The flow is an ordinary flow of the class of the draft. Instances run on the flow and reach me through FBFlow>>version.

My flow and I are immutable by convention, there is no guard: nothing may edit us after FBWorkflow>>createVersion. Older versions are reached through #previous only.
"
Class {
	#name : 'FBFlowVersion',
	#superclass : 'Object',
	#instVars : [
		'number',
		'createdAt',
		'previous',
		'flow'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'comparing' }
FBFlowVersion >> = anObject [

	"identity, also through a stand-in such as a database proxy, see FBFlow>>="
	^ self isIdenticalTo: anObject
]

{ #category : 'accessing' }
FBFlowVersion >> createdAt [
	^ createdAt
]

{ #category : 'accessing' }
FBFlowVersion >> createdAt: aDateAndTime [
	createdAt := aDateAndTime
]

{ #category : 'accessing' }
FBFlowVersion >> flow [
	^ flow
]

{ #category : 'accessing' }
FBFlowVersion >> flow: aFlow [
	flow := aFlow.
	aFlow version: self
]

{ #category : 'testing' }
FBFlowVersion >> isIdenticalTo: anObject [

	"What is no Object is a stand-in for another object, such as a database proxy, and decides for itself."
	^ self == anObject or: [ 
		  (anObject class includesBehavior: Object) not and: [ 
			  anObject isIdenticalTo: self ] ]
]

{ #category : 'accessing' }
FBFlowVersion >> number [
	^ number
]

{ #category : 'accessing' }
FBFlowVersion >> number: anInteger [
	number := anInteger
]

{ #category : 'accessing' }
FBFlowVersion >> previous [
	^ previous
]

{ #category : 'accessing' }
FBFlowVersion >> previous: aFBFlowVersion [
	previous := aFBFlowVersion
]
