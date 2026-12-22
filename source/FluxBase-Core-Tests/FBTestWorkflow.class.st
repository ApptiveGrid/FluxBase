"
A workflow whose draft is an FBTestFlow, that counts how often it is asked to discard test instances and whose switch #createsVersionOnDemand can be set.
"
Class {
	#name : 'FBTestWorkflow',
	#superclass : 'FBWorkflow',
	#instVars : [
		'discardCount',
		'createsVersionOnDemand'
	],
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'testing' }
FBTestWorkflow >> createsVersionOnDemand [
	^ createsVersionOnDemand == true
]

{ #category : 'accessing' }
FBTestWorkflow >> createsVersionOnDemand: aBoolean [
	createsVersionOnDemand := aBoolean
]

{ #category : 'accessing' }
FBTestWorkflow >> discardCount [
	^ discardCount ifNil: [ 0 ]
]

{ #category : 'testing' }
FBTestWorkflow >> discardTestInstance [
	discardCount := self discardCount + 1
]

{ #category : 'initialization' }
FBTestWorkflow >> newDraft [
	^ FBTestFlow new
]
