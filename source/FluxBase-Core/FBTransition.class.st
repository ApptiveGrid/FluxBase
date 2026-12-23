Class {
	#name : 'FBTransition',
	#superclass : 'Object',
	#instVars : [
		'id',
		'source',
		'target',
		'condition',
		'resultName'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'instance creation' }
FBTransition class >> source: aSourceNode target: aTargetNode [ 
	^ self new 
		source: aSourceNode;
		target: aTargetNode
]

{ #category : 'associating' }
FBTransition >> --> aNode [ 
	^ target --> aNode
]

{ #category : 'comparing' }
FBTransition >> = anObject [

	"Identity, like Object>>#=, only seen through a stand-in such as a database proxy. There is no equality by content here: two of us with the same id stay different. Overridden because collections ask #= and cannot be told to ask #isIdenticalTo:. #hash stays the identity hash, which a proxy forwards."
	^ self isIdenticalTo: anObject
]

{ #category : 'visiting' }
FBTransition >> acceptFluxBase: aVisitor [
	^ aVisitor visitTransition: self
]

{ #category : 'adding' }
FBTransition >> addTo: aFBNode [
	source := aFBNode.
	aFBNode addOutgoing: self.
	^ target
]

{ #category : 'as yet unclassified' }
FBTransition >> attach [ 
	source addOutgoing: self.
	target addIncoming: self.
]

{ #category : 'private' }
FBTransition >> checkSettingsSource: aTransition [
	"aTransition can give me its settings only if it is a transition of my class with my id"

	(aTransition class == self class and: [ aTransition id = id ]) ifFalse: [
		FBSettingsMismatch signal: 'a transition takes settings only from a transition of its class with its id' ]
]

{ #category : 'accessing' }
FBTransition >> condition [
	^ condition 
]

{ #category : 'accessing' }
FBTransition >> condition: anObject [

	condition := anObject.
	self reportSettingChange
]

{ #category : 'testing' }
FBTransition >> conditionMatches: anObject [
	condition ifNil: [ ^ true ].
	^ condition value: anObject 
]

{ #category : 'copying' }
FBTransition >> copySettingsFrom: aTransition [
	"Take over the settings of aTransition, a transition of my class with my id. My source and target stay as they are. See FBNode>>copySettingsFrom:"

	| settings |
	settings := aTransition copy.
	self checkSettingsSource: settings.
	self takeOverSettingsOf: settings.
	self reportSettingChange
]

{ #category : 'as yet unclassified' }
FBTransition >> detach [ 
	source removeOutgoing: self.
	target removeIncoming: self.
]

{ #category : 'testing' }
FBTransition >> hasCondition [
	^ condition notNil
]

{ #category : 'accessing' }
FBTransition >> id [

	^ id
]

{ #category : 'initialization' }
FBTransition >> initialize [ 
	super initialize.
	id := FBIdGenerator current newId
]

{ #category : 'testing' }
FBTransition >> isIdenticalTo: anObject [

	"What is no Object is a stand-in for another object, such as a database proxy, and decides for itself."
	^ self == anObject or: [ 
		  (anObject class includesBehavior: Object) not and: [ 
			  anObject isIdenticalTo: self ] ]
]

{ #category : 'copying' }
FBTransition >> postCopy [
	"A copy of me keeps my id and connects nothing yet: whoever copies me sets #source and #target (FBFlow>>copyGraphInto:)"

	super postCopy.
	source := nil.
	target := nil
]

{ #category : 'printing' }
FBTransition >> printOn: aStream [ 
	source printOn: aStream.
	aStream << ' --> '.
	target printOn: aStream
]

{ #category : 'private' }
FBTransition >> reportSettingChange [
	"a setting of mine changed. It counts as one of the node I leave. As long as that node does not hold me I am still being built and there is nothing to tell. Subclasses send this after changing a setting of their own"

	(source notNil and: [ source outgoing includes: self ])
		ifTrue: [ source reportSettingChange ]
]

{ #category : 'private' }
FBTransition >> reportStructureChange [
	"one of my ends changed. Nothing to tell as long as neither of my nodes holds me"

	(source notNil and: [ source outgoing includes: self ])
		ifTrue: [ ^ source reportStructureChange ].
	(target notNil and: [ target incoming includes: self ])
		ifTrue: [ target reportStructureChange ]
]

{ #category : 'accessing' }
FBTransition >> resultName [
    ^ resultName
]

{ #category : 'accessing' }
FBTransition >> resultName: aSymbol [
    resultName := aSymbol.
	self reportSettingChange
]

{ #category : 'executing' }
FBTransition >> resumeIn: anExecutor withToken: aToken value: aValue [
	"I was suspended instead of followed, because my target only proceeds on an explicit
	trigger (FBBaseActivation>>followTransition:withToken:). My target therefore has no
	activation yet, and the impulse is its input: it gets a fresh activation carrying
	aValue as its argument and is activated now, exactly as FBFlowExecutor>>step would
	have done had no trigger been required.

	aToken is the token my target would have been activated with. Without it the fresh
	activation carries a default token with no #splitId, and a join behind me opens a
	second FBJoinState that never reaches its expected count - see
	FBBaseActivation>>waitForNode:withToken:. Answers the fresh activation"

	| activation |
	activation := anExecutor newActivation: self.
	aToken ifNotNil: [ :token |
		activation token: token.
		"the step that parked me was my source's: it marked its own token #waiting
		(FBBaseActivation>>waitForNode:withToken:), and aToken is that token's child.
		A token persisted before #parent was a reference stops the walk, and the source
		keeps its mark - as it did all along"
		token parent ifNotNil: [ :parked | parked resumed ] ].
	activation argument: aValue.
	anExecutor activate: activation.
	^ activation
]

{ #category : 'accessing' }
FBTransition >> waitingNode [
	"the node that waits while I am suspended: my target, which was not activated because
	it requires a trigger. Counterpart of FBNode>>waitingNode - #suspended holds both
	kinds of waiting spot, so whoever asks something of the waiting node has to ask the
	suspension for it rather than test what it is. Two askers so far:
	FBBaseActivation>>waitForNode:withToken:, which asks it whether the wait should be
	reachable from outside, and ApptiveGrid, which reads it off an entry's #suspension to
	build a form link (see FBWaitingEntry)"
	^ target
]

{ #category : 'accessing' }
FBTransition >> source [
	^ source
]

{ #category : 'accessing' }
FBTransition >> source: aFBNode [
	source := aFBNode.
	self reportStructureChange
]

{ #category : 'accessing' }
FBTransition >> target [
	^ target
]

{ #category : 'accessing' }
FBTransition >> target: aFBNode [
	target := aFBNode.
	self reportStructureChange
]

{ #category : 'cancelling' }
FBTransition >> strandWithdrawn: aToken [
	"the strand parked on me - aToken - was taken back. The step that parked it was my
	source's, and it marked its own token #waiting (FBBaseActivation>>waitForNode:
	withToken:); aToken is that token's child. The mark comes off the way
	#resumeIn:withToken:value: takes it off: the wait is over, if not the way it was
	meant to end. A token from before #parent was a reference stops the walk"
	aToken parent ifNotNil: [ :parked | parked resumed ]
]

{ #category : 'private' }
FBTransition >> structureInstVarNames [
	"the instance variables that are not settings, see FBNode>>structureInstVarNames"

	^ #( id source target )
]

{ #category : 'private' }
FBTransition >> takeOverSettingsOf: aCopy [
	"aCopy is a copy of a transition of my class. Written directly, whoever sends this reports"

	(self class allInstVarNames copyWithoutAll: self structureInstVarNames) do: [ :each |
		self instVarNamed: each put: (aCopy instVarNamed: each) ]
]
