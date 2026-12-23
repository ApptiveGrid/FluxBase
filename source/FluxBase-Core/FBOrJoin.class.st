Class {
	#name : 'FBOrJoin',
	#superclass : 'FBMergeGateway',
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'instance creation' }
FBOrJoin class >> typeName [

	^ #orJoin
]

{ #category : 'testing' }
FBOrJoin >> allowsRewind [
	"the arrivals I collected are kept in a join state"

	^ false
]

{ #category : 'as yet unclassified' }
FBOrJoin >> defaultBehaviorClass [
	^ FBJoinBehavior
]
