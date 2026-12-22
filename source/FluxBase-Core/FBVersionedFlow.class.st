"
A version of the flow of an FBWorkflow: a copy of the graph of its draft, with a number (1, 2, 3, ...), the time it was made and the version before it (nil for the first). Instances hold their version directly.

A version is immutable by convention, there is no guard: nothing may edit it after FBWorkflow>>createVersion.
"
Class {
	#name : 'FBVersionedFlow',
	#superclass : 'FBFlow',
	#instVars : [
		'number',
		'createdAt',
		'previous'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'accessing' }
FBVersionedFlow >> activationClass [
	"my workflow decides, so that an application needs no subclass of me"

	^ workflow
		  ifNil: [ super activationClass ]
		  ifNotNil: [ :aWorkflow | aWorkflow activationClass ]
]

{ #category : 'accessing' }
FBVersionedFlow >> createdAt [
	^ createdAt
]

{ #category : 'accessing' }
FBVersionedFlow >> createdAt: aDateAndTime [
	createdAt := aDateAndTime
]

{ #category : 'accessing' }
FBVersionedFlow >> number [
	^ number
]

{ #category : 'accessing' }
FBVersionedFlow >> number: anInteger [
	number := anInteger
]

{ #category : 'accessing' }
FBVersionedFlow >> previous [
	^ previous
]

{ #category : 'accessing' }
FBVersionedFlow >> previous: aFBVersionedFlow [
	previous := aFBVersionedFlow
]

{ #category : 'accessing' }
FBVersionedFlow >> start [
	"I am not edited, so unlike a draft I make no start node when I am read: nil if my draft had none"

	^ start
]
