Class {
	#name : 'FBProperties',
	#superclass : 'Object',
	#instVars : [
		'dictionary',
		'schema'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'enumerating' }
FBProperties >> anySatisfy: aBlock [ 
	^ dictionary anySatisfy: aBlock 
]

{ #category : 'accessing' }
FBProperties >> associations [
	^ dictionary associations 
]

{ #category : 'accessing' }
FBProperties >> at: key [ 
	^ dictionary at: key
]

{ #category : 'accessing' }
FBProperties >> at: key ifAbsent: aBlock [

	^ dictionary at: key ifAbsent: aBlock
]

{ #category : 'accessing' }
FBProperties >> at: key ifPresent: aBlock [

	^ dictionary at: key ifPresent: aBlock
]

{ #category : 'accessing' }
FBProperties >> at: key put: anObject [
	dictionary 
		at: key
		put: (schema 
			ifNotNil: [ 
				schema 
					at: key
					ifPresent: [:s| s read: anObject ]
					ifAbsent: [ anObject ] ]
			ifNil: [ anObject ])
]

{ #category : 'enumerating' }
FBProperties >> do: aBlock [
	dictionary do: aBlock 
]

{ #category : 'initialization' }
FBProperties >> initialize [ 
	super initialize.
	dictionary := OrderedDictionary new.
]

{ #category : 'enumerating' }
FBProperties >> keysAndValuesDo: aBlock [ 
	dictionary keysAndValuesDo: aBlock 
]

{ #category : 'copying' }
FBProperties >> postCopy [
	"A copy has its own keys and values, in the same order; the value objects and the schema are shared"

	super postCopy.
	dictionary := dictionary copy
]

{ #category : 'printing' }
FBProperties >> printOn: aStream [ 
	aStream << 'properties: '.
	dictionary printOn: aStream
]

{ #category : 'copying' }
FBProperties >> replaceValues: aBlock [
	"Replace every value by what aBlock answers for its key and itself. Unlike #at:put: this does not read the new value through the schema: it is a stored value already, not an input"

	dictionary keys do: [ :key |
		dictionary at: key put: (aBlock value: key value: (dictionary at: key)) ]
]

{ #category : 'accessing' }
FBProperties >> schema [

	^ schema
]

{ #category : 'accessing' }
FBProperties >> schema: anObject [

	schema := anObject
]

{ #category : 'enumerating' }
FBProperties >> select: aBlock [
	^ dictionary select: aBlock 
]
