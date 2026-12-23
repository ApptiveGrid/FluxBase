Class {
	#name : 'FBNode',
	#superclass : 'Object',
	#instVars : [
		'id',
		'name',
		'flow',
		'incoming',
		'outgoing',
		'behaviorClass',
		'properties'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'testing' }
FBNode class >> isAbstract [

	^ self == FBNode
]

{ #category : 'instance creation' }
FBNode class >> named: aString [ 
	^ self new 
		name: aString
]

{ #category : 'associating' }
FBNode >> --> aNode [ 
	^ aNode addTo: self.

]

{ #category : 'comparing' }
FBNode >> = anObject [

	"Identity, like Object>>#=, only seen through a stand-in such as a database proxy. There is no equality by content here: two of us with the same id stay different. Overridden because collections ask #= and cannot be told to ask #isIdenticalTo:. #hash stays the identity hash, which a proxy forwards."
	^ self isIdenticalTo: anObject
]

{ #category : 'instance creation' }
FBNode >> activateWith: anFBActivation [
	anFBActivation node: self. 
	^ self behaviorClass new
		activation: anFBActivation;
		execute	
]

{ #category : 'connecting' }
FBNode >> addIncoming: aFBTransition [ 
	(incoming includes: aFBTransition) ifTrue: [ ^ self ]. 

	self checkForCycle.
	incoming add: aFBTransition.
	self reportStructureChange.
	"nodes can be connected in multiple ways not necessarily early connected
	to the start node. So we try to propagate the flow whenever there is a 
	new transition"
	(flow isNil and: [ aFBTransition source flow notNil ])
		ifTrue: [ 
			self flow: aFBTransition source flow ].

]

{ #category : 'connecting' }
FBNode >> addIncomingNode: aFBNode [ 
	self addIncoming: (self transitionClass source: aFBNode target: self).
	^ aFBNode 
]

{ #category : 'connecting' }
FBNode >> addOutgoing: aFBTransition [ 
	(outgoing includes: aFBTransition) ifTrue: [ ^ self ]. 
	
	self checkForCycle
	outgoing add: aFBTransition.
	self reportStructureChange.
	aFBTransition target addIncoming: aFBTransition.
	"nodes can be connected in multiple ways not necessarily early connected
	to the start node. So we try to propagate the flow whenever there is a 
	new transition"

	(flow isNil and: [ aFBTransition target flow notNil ])
		ifTrue: [ 
			self flow: aFBTransition target flow ].

]

{ #category : 'connecting' }
FBNode >> addOutgoingNode: aFBNode [ 
	self addOutgoing: (self transitionClass source: self target: aFBNode).
	^ aFBNode 
]

{ #category : 'adding' }
FBNode >> addTo: aFBNode [
	aFBNode addOutgoingNode: self.
	^ self
]

{ #category : 'accessing' }
FBNode >> behaviorClass [

	^ behaviorClass ifNil: [ self defaultBehaviorClass ]
]

{ #category : 'accessing' }
FBNode >> behaviorClass: anObject [

	behaviorClass := anObject.
	self reportSettingChange
]

{ #category : 'connecting' }
FBNode >> checkForCycle [ 
	| nodes |
	flow 
		ifNotNil: [self checkForCycle: flow nodes ]
		ifNil: [ 
			nodes := Set new.
			self collectionNeighborsIn: nodes.
			self checkForCycle: nodes  ].

	
]

{ #category : 'connecting' }
FBNode >> checkForCycle: aCollection [
	(FBTopologicalSorter new 
		nodes: aCollection; 
		hasCycle) 
			ifTrue: [ FBFlowIsCyclic signal: 'flow contains a cycle' ]
]

{ #category : 'private' }
FBNode >> checkSettingsSource: aNode [
	"aNode can give me its settings only if it is a node of my class with my id"

	(aNode class == self class and: [ aNode id = id ]) ifFalse: [
		FBSettingsMismatch signal: 'a node takes settings only from a node of its class with its id' ]
]

{ #category : 'as yet unclassified' }
FBNode >> collectionNeighborsIn: aCollection [ 
	(aCollection includes: self) ifTrue: [ ^ self ].
	aCollection add: self.
	incoming do: [:each | each source collectionNeighborsIn: aCollection ].
	outgoing do: [:each | each target collectionNeighborsIn: aCollection ].

]

{ #category : 'converting' }
FBNode >> convertTo: aClass [
	"Answer a new instance of aClass carrying over this node's identity and
	connections: id, name, properties, behaviorClass override (only if it was
	actually set on the receiver), flow, and incoming/outgoing transitions
	(repointed to the new node). The receiver ends up fully detached from the
	flow graph -- it is not itself removed from anywhere, it simply becomes
	unreferenced once nothing else points at it.

	Used to migrate a persisted node to a different, structurally compatible
	node class -- see FBFlow>>convertNode:toClass:."
	| newNode |
	newNode := aClass new.
	newNode setId: id.
	newNode name: name.
	newNode properties: properties.
	behaviorClass ifNotNil: [ newNode behaviorClass: behaviorClass ].
	newNode setFlow: flow.
	newNode setIncoming: incoming copy.
	newNode setOutgoing: outgoing copy.
	incoming do: [ :each | each target: newNode ].
	outgoing do: [ :each | each source: newNode ].
	^ newNode
]

{ #category : 'copying' }
FBNode >> copyOfPropertyValue: aValue at: aKey [
	"hook: what a copy of me holds as the value of its property aKey, which in me is aValue. Sent to the copy by #postCopy. By default the value is shared; override to copy a value the node owns, and keep sharing what is a resource the node only refers to"

	^ aValue
]

{ #category : 'copying' }
FBNode >> copySettingsFrom: aNode [
	"Take over the settings of aNode, a node of my class with my id, and those of its outgoing transitions, matched by their ids. A setting is what a copy of me holds besides my place in the graph (#structureInstVarNames): I take them from a copy of aNode, so they are as deep as those of FBFlow>>copyGraphInto:. My connections stay as they are. Signals FBSettingsMismatch, before anything is changed, if aNode is of another class, has another id or other outgoing transitions. A draft is told of one setting change"

	| settings transitionSettings |
	"ask the copy: a proxy for aNode answers its own class"
	settings := aNode copy.
	self checkSettingsSource: settings.
	transitionSettings := self outgoingSettingsFrom: aNode.
	self takeOverSettingsOf: settings.
	transitionSettings do: [ :each | each key takeOverSettingsOf: each value ].
	self reportSettingChange
]

{ #category : 'accessing' }
FBNode >> defaultBehaviorClass [
	self subclassResponsibility
]

{ #category : 'as yet unclassified' }
FBNode >> detach [
	incoming copy do: #detach.
	outgoing copy do: #detach.
]

{ #category : 'execution' }
FBNode >> effectiveOutgoingFor: anActivation [
	"the transitions to actually follow once this node's activation is done:
	its own #outgoing if it has any, otherwise (unless this node is itself
	already a flow terminal) a synthesized, ad-hoc transition to an implicit
	join/end node - never persisted, never wired into any real node's own
	#outgoing/#incoming, and never added to the flow definition - resolved
	through the current executor so a node reached from inside a parallel
	scope implicitly joins that scope, and a node reached at the outermost
	level implicitly reaches the flow's end. see FBBaseExecutor>>impliedTransitionFrom:"

	outgoing isEmpty ifFalse: [ ^ outgoing ].
	self isFlowTerminal ifTrue: [ ^ #() ].
	^ Array with: (anActivation instance executor impliedTransitionFrom: self)
]

{ #category : 'as yet unclassified' }
FBNode >> findEnd [
	(self isKindOf: FBEndEvent) ifTrue: [ ^ self ]. 
	outgoing do: [ :transition |
		(transition target findEnd ifNotNil: [:end | ^ end ]) ].
	^ nil
]

{ #category : 'accessing' }
FBNode >> flow [
	^ flow 
]

{ #category : 'initialization' }
FBNode >> flow: aFBFlow [ 
	flow ifNil: [.
		aFBFlow addNode: self ].
	self propagateFlow 

]

{ #category : 'accessing' }
FBNode >> id [
	^ id
]

{ #category : 'accessing' }
FBNode >> incoming [

	^ incoming
]

{ #category : 'accessing' }
FBNode >> incomingNodes [

	^ incoming collect: #source
]

{ #category : 'initialization' }
FBNode >> initialize [ 
	super initialize.
	id := FBIdGenerator current newId.
	incoming := OrderedCollection new.
	outgoing := OrderedCollection new
]

{ #category : 'testing' }
FBNode >> isFlowTerminal [
	"true for a node that already represents 'nothing more happens after
	this' (e.g. FBEndEvent) - #effectiveOutgoingFor: must not synthesize an
	implicit continuation past one of these"

	^ false
]

{ #category : 'testing' }
FBNode >> isIdenticalTo: anObject [

	"What is no Object is a stand-in for another object, such as a database proxy, and decides for itself."
	^ self == anObject or: [ 
		  (anObject class includesBehavior: Object) not and: [ 
			  anObject isIdenticalTo: self ] ]
]

{ #category : 'accessing' }
FBNode >> lastValueIn: aFBFlowExecutor [
	^ aFBFlowExecutor lastValueOf: self
]

{ #category : 'accessing' }
FBNode >> metadataSchema [
	^ self behaviorClass metadataSchema
]

{ #category : 'accessing' }
FBNode >> name [
	^ name
]

{ #category : 'accessing' }
FBNode >> name: aString [ 
	name := aString.
	self reportSettingChange
]

{ #category : 'as yet unclassified' }
FBNode >> neighbourNodes [
	^ ((incoming collect: #source), (outgoing collect: #target)) add: self; yourself
]

{ #category : 'accessing' }
FBNode >> outgoing [
	^ outgoing
]

{ #category : 'accessing' }
FBNode >> outgoingNodes [

	^ outgoing collect: #target
]

{ #category : 'private' }
FBNode >> outgoingSettingsFrom: aNode [
	"each of my outgoing transitions with a copy of the one of aNode that has its id. Signals FBSettingsMismatch if the two of us do not have the same transitions"

	| theirs |
	theirs := aNode outgoing.
	theirs size = outgoing size ifFalse: [
		FBSettingsMismatch signal: 'the nodes have different outgoing transitions' ].
	^ outgoing asArray collect: [ :own |
		  | settings |
		  settings := (theirs
			               detect: [ :each | each id = own id ]
			               ifNone: [ FBSettingsMismatch signal: 'the nodes have different outgoing transitions' ]) copy.
		  own checkSettingsSource: settings.
		  own -> settings ]
]

{ #category : 'services' }
FBNode >> outputFor: anActivation [
	"hook so that the output of an activation can be specifically computed according to the kind of node being processed.
	default behavior is to propagate the activation value"
	
	^ anActivation value
]

{ #category : 'testing' }
FBNode >> isDeferredChoice [
	"hook: am I an FBDeferredChoice - a split of which one branch goes on, the first one
	whose wait is resumed? Asked of the node that opened a pass when a wait in it goes
	on (FBFlowInstance>>decideDeferredChoiceWonBy:)"
	^ false
]

{ #category : 'testing' }
FBNode >> parksOnEntry [
	"hook: does entering me park the strand - a transition into me suspended
	(#requiresTrigger), or my own execution waiting (FBWait, FBRemoteFlowTask)? What a
	deferred choice asks of its branches (FBDeferredChoiceBehavior)"
	^ self requiresTrigger
]

{ #category : 'private' }
FBNode >> reportSettingChange [
	"a setting of mine changed. Without a flow I am not part of a graph yet and there is nobody to tell"

	flow ifNotNil: [ flow reportSettingChangeAt: self ]
]

{ #category : 'private' }
FBNode >> reportStructureChange [
	"my connections changed"

	flow ifNotNil: [ flow reportStructureChange ]
]

{ #category : 'testing' }
FBNode >> requiresTrigger [
	"hook: does this node only proceed on an explicit external trigger (e.g. a
	submitted form)? such a node must not be activated when a transition into it is
	followed - the transition is suspended instead, see
	FBBaseActivation>>followTransition:withToken:"

	^ false
]

{ #category : 'testing' }
FBNode >> isExternallyResumable [
	"hook: should a wait at this node be made reachable from outside, that is, get an
	entry in the flow instance's FBWaitingRegistry? A form node and a remote sub flow
	node have a waker outside the image and answer true; a condition wait on a date has
	none and does not. Being reachable is a release, so it is asked of each node rather
	than granted to everything that waits.

	Sits next to #requiresTrigger, the other question asked of a node around a
	transition into it. Read by FBBaseActivation>>waitForNode:withToken: - through
	FBTransition>>waitingNode / FBNode>>waitingNode, since a suspension is a transition
	in one case and a node in the other"

	^ false
]

{ #category : 'copying' }
FBNode >> postCopy [
	"A copy of me keeps my id and is detached: it belongs to no flow and has no transitions (FBFlow>>copyGraphInto: connects the copies). Its properties are its own, their values are what #copyOfPropertyValue:at: answers. Everything else is shared with me."

	super postCopy.
	flow := nil.
	incoming := incoming copyEmpty.
	outgoing := outgoing copyEmpty.
	properties ifNotNil: [
		properties := properties copy.
		properties replaceValues: [ :key :value | self copyOfPropertyValue: value at: key ] ]
]

{ #category : 'printing' }
FBNode >> printOn: aStream [ 
	aStream << 'node name=' << name asString
]

{ #category : 'as yet unclassified' }
FBNode >> propagateFlow [
	"try setting the flow in the neighbor nodes. This can bubble
	up and down to be sure every node has a flow set"
	incoming do: [ :each |
		each source flow isNil ifTrue: [
			each source flow: flow.
			each source propagateFlow ] ].
	outgoing do: [ :each |
		each target flow isNil ifTrue: [
			each target flow: flow.
			each target propagateFlow ] ]
]

{ #category : 'accessing' }
FBNode >> properties [
	^ properties
]

{ #category : 'as yet unclassified' }
FBNode >> properties: anObject [

	properties := anObject.
	self reportSettingChange
]

{ #category : 'properties' }
FBNode >> propertiesDo: aBlock [ 
	properties ifNil: [ ^ self ].
	^ properties keysAndValuesDo: aBlock 
]

{ #category : 'properties' }
FBNode >> propertyAt: aString [ 
	properties ifNil: [ ^ nil ].
	^ self properties at: aString ifAbsent: [ nil ]
]

{ #category : 'as yet unclassified' }
FBNode >> propertyAt: aString ifAbsent: aBlock [
	properties ifNil: [ ^ aBlock value ].
	^ properties at: aString ifAbsent: aBlock
]

{ #category : 'properties' }
FBNode >> propertyAt: key put: aValue [ 
	properties ifNil: [ properties := FBProperties new ].
	properties 
		at: key 
		put: aValue.
	self reportSettingChange
]

{ #category : 'as yet unclassified' }
FBNode >> propertySchema [
	^ self behaviorClass propertySchema
]

{ #category : 'accessing' }
FBNode >> propertySchemaAt: aString [ 
	^ self propertySchema at: aString
]

{ #category : 'accessing' }
FBNode >> propertySchemaAt: aString put: aType [
	^ self propertySchema 
		at: aString
		put: aType
]

{ #category : 'removing' }
FBNode >> remove [ 
	self detach.
	flow basicRemoveNode: self.
]

{ #category : 'removing' }
FBNode >> removeIncoming: aFBTransition [ 
	incoming remove: aFBTransition.
	self reportStructureChange
]

{ #category : 'removing' }
FBNode >> removeOutgoing: aFBTransition [ 
	outgoing remove: aFBTransition.
	self reportStructureChange
]

{ #category : 'as yet unclassified' }
FBNode >> resultTransition: aSymbol [
    "convenience analogous to #when: -- builds an unattached transition to self,
    tagged with resultName, for wiring result-specific outgoing branches
    (e.g. from a FBSubFlowNode). use as: aNode --> (target resultTransition: #error)"
    ^ self transitionClass new
        target: self;
        resultName: aSymbol;
        yourself
]

{ #category : 'executing' }
FBNode >> resumeIn: anExecutor withToken: aToken value: aValue [
	"I was activated and then parked inside my own execution - a condition that did not
	hold (FBWaitForConditionBehavior). My activation is still standing; aToken is the
	token it parked with, and it is put back on it: inside a parallel scope one
	activation serves every iteration of a node, and a later iteration may have run it
	since and left its own token there - the slot the resumed value goes into is read
	off the token (FBParallelActivation>>iterationIndex). The impulse is my result rather
	than my input: it becomes my activation's #value and my outgoing transitions are
	followed, the way the wait would have gone on had the condition held.

	Taking the parked activation back up rather than minting a fresh one is what keeps
	the branch identity across a condition wait - see
	FBWaitForConditionBehaviorTest>>testResumingAConditionWaitBehindASplitCompletesTheJoin.

	The activation marked itself #waiting when it parked (FBBaseActivation>>waitForNode:
	withToken:), so it is the one to take out of that here - and the one to mark #done,
	in the order FBTaskBehavior>>execute uses: value, done, follow. Nothing marks a
	step done centrally, and a wait that only followed on would stay #created for good.
	Answers the activation"

	| activation |
	activation := anExecutor activationOf: self.
	aToken ifNotNil: [ activation token: aToken ].
	activation resumed.
	activation value: aValue.
	activation done.
	activation followAllOutgoing.
	^ activation
]

{ #category : 'accessing' }
FBNode >> waitingNode [
	"I am the node that waits while I am suspended: a condition wait parks its own node,
	not a transition into it. See FBTransition>>waitingNode for the other case and for
	who asks"
	^ self
]

{ #category : 'initialization' }
FBNode >> setFlow: aFlow [
	flow := aFlow
]

{ #category : 'initialization' }
FBNode >> setId: anId [
	"Low-level identity setter, used only by #convertTo: when migrating a
	persisted node to a different node class while preserving its id."
	id := anId
]

{ #category : 'initialization' }
FBNode >> setIncoming: aCollection [
	"Low-level setter, used only by #convertTo:."
	incoming := aCollection
]

{ #category : 'initialization' }
FBNode >> setOutgoing: aCollection [
	"Low-level setter, used only by #convertTo:."
	outgoing := aCollection
]

{ #category : 'connecting' }
FBNode >> transitionClass [
	^ FBFlow transitionClass
]

{ #category : 'accessing' }
FBNode >> producedValue [
	"what a plain task hands out as its result when it runs - FBTaskBehavior>>execute
	writes it to the activation. Nothing by default; a node kind that produces a fixed
	value overrides this (FBPluggableTask configures it through #produces:).

	Used to be #value, the same selector FBActivation>>value carries for the result of a
	step, which read as 'activation value: self node value' - the result on the left, the
	order on the right, under one name. FBActivation>>value stays: it is the result, with
	#argument as its counterpart"
	^ nil
]

{ #category : 'as yet unclassified' }
FBNode >> when: aBlock [ 
	^ self transitionClass new 
		target: self;
		condition: aBlock
]

{ #category : 'testing' }
FBNode >> opensCallScope [
	"does the scope I open count as a sub flow call for the recursion guard? Only
	FBSubFlowNode does; a parallel node opens a scope per iteration that is nesting, not
	calling. See FBScope>>callDepth"
	^ false
]

{ #category : 'testing' }
FBNode >> collectsArrivals [
	"hook: am I a join that keeps the arrivals of a pass in an FBJoinState? Asked by
	FBFlowInstance>>rewindTo:"

	^ false
]

{ #category : 'cancelling' }
FBNode >> strandWithdrawn: aToken [
	"the strand parked on me was taken back. Nothing to unmark here: a node parks its own
	activation's token, and that is the token taken - it reads #cancelled now, see
	FBToken>>cancelled. The counterpart of FBTransition>>strandWithdrawn:"
]

{ #category : 'private' }
FBNode >> structureInstVarNames [
	"the instance variables that are not settings: who I am and how I am connected. Every other one is a setting, taken over by #copySettingsFrom:"

	^ #( id flow incoming outgoing )
]

{ #category : 'private' }
FBNode >> takeOverSettingsOf: aCopy [
	"aCopy is a copy of a node of my class. Written directly, whoever sends this reports"

	(self class allInstVarNames copyWithoutAll: self structureInstVarNames) do: [ :each |
		self instVarNamed: each put: (aCopy instVarNamed: each) ]
]
