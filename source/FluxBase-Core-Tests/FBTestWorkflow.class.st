"
A workflow whose draft is an FBTestFlow, that counts how often it is asked to discard test instances, remembers the nodes it is asked to reset test instances before and whose switches #createsVersionOnDemand and #keepsVersionHistory can be set.
"
Class {
	#name : 'FBTestWorkflow',
	#superclass : 'FBWorkflow',
	#instVars : [
		'discardCount',
		'createsVersionOnDemand',
		'keepsVersionHistory',
		'resetNodes'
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
FBTestWorkflow >> forgetReports [
	"start counting again, for a test that is only interested in what follows"

	discardCount := nil.
	resetNodes := nil
]

{ #category : 'testing' }
FBTestWorkflow >> keepsVersionHistory [
	^ keepsVersionHistory ~= false
]

{ #category : 'accessing' }
FBTestWorkflow >> keepsVersionHistory: aBoolean [
	keepsVersionHistory := aBoolean
]

{ #category : 'initialization' }
FBTestWorkflow >> newDraft [
	^ FBTestFlow new
]

{ #category : 'accessing' }
FBTestWorkflow >> resetNodes [
	^ resetNodes ifNil: [ #(  ) ]
]

{ #category : 'testing' }
FBTestWorkflow >> resetTestInstanceBefore: aNode [
	resetNodes := self resetNodes copyWith: aNode
]
