Class {
	#name : 'FBParallelJoinNode',
	#superclass : 'FBTask',
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'testing' }
FBParallelJoinNode class >> isAbstract [

	^ true
]

{ #category : 'testing' }
FBParallelJoinNode >> allowsRewind [
	"I close the iterations of a parallel node"

	^ false
]

{ #category : 'as yet unclassified' }
FBParallelJoinNode >> defaultBehaviorClass [
	^ FBParallelJoinNodeBehavior
]
