Class {
	#name : 'FBAndJoin',
	#superclass : 'FBMergeGateway',
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'instance creation' }
FBAndJoin class >> typeName [

	^ #andJoin
]

{ #category : 'testing' }
FBAndJoin >> allowsRewind [
	"the arrivals I collected are kept in a join state"

	^ false
]

{ #category : 'as yet unclassified' }
FBAndJoin >> defaultBehaviorClass [
	^ FBJoinBehavior
]
