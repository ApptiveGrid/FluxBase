Class {
	#name : 'FBFlow',
	#superclass : 'Object',
	#instVars : [
		'name',
		'start',
		'nodesMap',
		'workflow',
		'version'
	],
	#classInstVars : [
		'activationClass',
		'transitionClass'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'accessing' }
FBFlow class >> activationClass [ 
	^ activationClass ifNil: [
		activationClass := self defaultActivationClass ]
]

{ #category : 'accessing' }
FBFlow class >> activationClass: anObject [

	activationClass := anObject
]

{ #category : 'as yet unclassified' }
FBFlow class >> complex [
	<sampleInstance>
	| start end one two three four five six seven eight nine |
	start := FBStartEvent new.
	end := FBEndEvent new.
	one := FBTask named: 'one'.
	two := FBTask named: 'two'.
	three := FBTask named: 'three'.
	four := FBTask named: 'four'.
	five := FBTask named: 'five'.
	six := FBTask named: 'six'.
	seven := FBTask named: 'seven'.
	eight := FBTask named: 'eight'.
	nine := FBTask named: 'nine'.
	
	start --> one --> two --> three --> four.
	three --> six.
	two --> five --> six.
	one --> seven --> eight.
	seven --> nine.
	^ FBFlow new start: start
]

{ #category : 'accessing' }
FBFlow class >> defaultActivationClass [
	^ FBActivation 
]

{ #category : 'accessing' }
FBFlow class >> defaultTransitionClass [
	^ FBTransition 
]

{ #category : 'tests' }
FBFlow class >> gatewayedFlow [ 
	<sampleInstance>
	| start end bigger smaller gateway value |
	start := FBStartEvent new.
	value := FBTestTask named: 'generate random number'.
	bigger := FBTask named: 'bigger'.
	smaller := FBTask named: 'smaller'.
	end := FBEndEvent new.
	gateway := (FBExclusiveGateway named: '>= 5 | < 5').
	gateway --> (bigger when: [:x | x >= 5 ]) --> end.
	gateway --> (smaller when: [:x | x < 5 ]) --> end.
	start --> value --> gateway.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> nestedParallelFlowImplicit [
	"same shape as #nestedParallelFlowJoined, but without any explicit join
	or end node at all - 'task' just dead-ends. Used to regression-test that
	FBNode>>effectiveOutgoingFor: correctly synthesizes an implicit join per
	scope (and, eventually, an implicit flow end) instead of the flow just
	silently stopping partway"
	<sampleInstance>
	| start outerFork innerFork task |
	start := FBStartEvent new.
	outerFork := start addOutgoingNode: (FBParallelNode named: 'outer fork').
	innerFork := outerFork addOutgoingNode: (FBParallelNode named: 'inner fork').
	task := innerFork addOutgoingNode: ((FBPluggableTask named: 'task') block: [ :activation | activation value: activation argument ]).

	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> nestedParallelFlowJoined [
	"a parallel node whose own branch contains another, nested parallel node
	(split into its own join before rejoining the outer split's join). Used to
	characterize/regression-test the 'parallel node in parallel node' bug:
	each outer iteration must see its own, correctly-scoped inner join result
	instead of leaking/crashing against a sibling iteration's state"
	<sampleInstance>
	| start end outerFork innerFork task innerJoin outerJoin |
	start := FBStartEvent new.
	outerFork := start addOutgoingNode: (FBParallelNode named: 'outer fork').
	innerFork := outerFork addOutgoingNode: (FBParallelNode named: 'inner fork').
	task := innerFork addOutgoingNode: ((FBPluggableTask named: 'task') block: [ :activation | activation value: activation argument ]).
	innerJoin := task addOutgoingNode: (FBParallelJoinNode named: 'inner join').
	outerJoin := innerJoin addOutgoingNode: (FBParallelJoinNode named: 'outer join').
	end := outerJoin addOutgoingNode: FBEndEvent new.

	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> parallelFlowJoined [ 
	<sampleInstance>
	| start end parallel p1 p2 join |
	start := FBStartEvent new.
	parallel := start addOutgoingNode: (FBParallelNode named: 'parallel fork').
	p1 := parallel addOutgoingNode: (FBTestTask named: 'p1 task').
	p2 := p1 addOutgoingNode: (FBTestTask named: 'p2 task').
	join := p2 addOutgoingNode: (FBParallelJoinNode named: 'join').
	end := join addOutgoingNode: FBEndEvent new.
	
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> parallelFlowNoOutgoing [
	"a parallel node with no outgoing transition at all - literally the last
	node in the flow, no loop body. Regression fixture for the 'never stops'
	bug (Board-Ticket CMSIs-lZ3HA)."
	<sampleInstance>
	| start |
	start := FBStartEvent new.
	start addOutgoingNode: (FBParallelNode named: 'parallel task').
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> parallelFlowOpen [
	<sampleInstance>
	| start end parallel p1 p2 |
	start := FBStartEvent new.
	parallel := start addOutgoingNode: (FBParallelNode named: 'parallel task').
	p1 := parallel addOutgoingNode: (FBTestTask named: 'p1 task').
	p2 := p1 addOutgoingNode: (FBTestTask named: 'p2 task').
	end := p2 addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> parallelFlowWaiting [
	<sampleInstance>
	| start end parallel p1 wait |
	start := FBStartEvent new.
	p1 := start addOutgoingNode: ((FBPluggableTask named: 'bypass') block: [ :activation | activation value: activation argument ]).
	parallel := p1 addOutgoingNode: (FBParallelNode named: 'parallel task').
	p1 addOutgoingNode:  (FBTestTask named: 'p2 task').
	wait := FBPluggableWait new condition: [ :x |false ]; yourself.
	p1 := parallel addOutgoingNode: (wait).
	end := wait addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> simpleFlow [ 
	<sampleInstance>
	| start end intermediate |
	start := FBStartEvent new.
	intermediate := start addOutgoingNode: (FBTask named: 'simple task').
	end := intermediate addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> simpleFlowWithError [
	<sampleInstance>
	| start end intermediate |
	start := FBStartEvent new.
	intermediate := start addOutgoingNode: (FBErrorTestTask  named: 'simple task with handled error').
	end := intermediate addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> simpleFlowWithSystemError [
	<sampleInstance>
	| start end intermediate |
	start := FBStartEvent new.
	intermediate := start addOutgoingNode: (FBSystemErrorTestTask  named: 'simple task with unhandled error').
	end := intermediate addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBFlow class >> simpleWaitFlow [ 
	<sampleInstance>
	| start end wait |
	start := FBStartEvent new.
	end := FBEndEvent new.
	wait := FBPluggableWait new condition: [ :x | x odd ].
	start --> wait --> end.
	^ FBFlow new start: start
]

{ #category : 'accessing' }
FBFlow class >> transitionClass [ 
	^ transitionClass ifNil: [
		transitionClass := self defaultTransitionClass ]
]

{ #category : 'accessing' }
FBFlow class >> transitionClass: anObject [

	transitionClass := anObject
]

{ #category : 'as yet unclassified' }
FBFlow class >> withCycle [
	<sampleInstance>
	| start end one two three four five six seven eight nine |
	start := FBStartEvent new.
	end := FBEndEvent new.
	one := FBTask named: 'one'.
	two := FBTask named: 'two'.
	three := FBTask named: 'three'.
	four := FBTask named: 'four'.
	five := FBTask named: 'five'.
	six := FBTask named: 'six'.
	seven := FBTask named: 'seven'.
	eight := FBTask named: 'eight'.
	nine := FBTask named: 'nine'.
	
	start --> one --> two --> three --> four.
	three --> six.
	"add cycle"
	six --> five --> two.
	one --> seven --> eight.
	seven --> nine.
	nine --> five.
	^ FBFlow new start: start
]

{ #category : 'as yet unclassified' }
FBFlow class >> withCycleForce [
	<sampleInstance>
	| start end one two three four five six seven eight nine |
	start := FBStartEvent new.
	end := FBEndEvent new.
	one := FBTask named: 'one'.
	two := FBTask named: 'two'.
	three := FBTask named: 'three'.
	four := FBTask named: 'four'.
	five := FBTask named: 'five'.
	six := FBTask named: 'six'.
	seven := FBTask named: 'seven'.
	eight := FBTask named: 'eight'.
	nine := FBTask named: 'nine'.
	
	[ start --> one --> two --> three --> four.
	three --> six.
	"add cycle"
	six --> five --> two.
	one --> seven --> eight.
	seven --> nine.
	nine --> five ] 
		on: FBFlowIsCyclic 
		do: [:err | err resume ].
	^ FBFlow new start: start
]

{ #category : 'comparing' }
FBFlow >> = anObject [

	"Identity, like Object>>#=, only seen through a stand-in such as a database proxy. There is no equality by content here: two of us with the same id stay different. Overridden because collections ask #= and cannot be told to ask #isIdenticalTo:. #hash stays the identity hash, which a proxy forwards."
	^ self isIdenticalTo: anObject
]

{ #category : 'visiting' }
FBFlow >> acceptFluxBase: aFBVisitor [
	^ aFBVisitor visitFlow: self
]

{ #category : 'accessing' }
FBFlow >> activationClass [ 
	^ self class activationClass
]

{ #category : 'adding' }
FBFlow >> addNode: aFBNode [
	nodesMap 
		at: aFBNode id 
		ifAbsent: [ 
			aFBNode setFlow: self.
			nodesMap at: aFBNode id put: aFBNode.
			self reportStructureChange ]
]

{ #category : 'removing' }
FBFlow >> basicRemoveNode: aNode [ 
	nodesMap removeKey: aNode id.
	"the variable and not #start, which would make a new start node"
	(aNode isIdenticalTo: start) ifTrue: [ start := nil ].
	self reportStructureChange
]

{ #category : 'converting' }
FBFlow >> convertNode: aNode toClass: aClass [
	"Replace aNode -- one of my nodes -- with a new instance of aClass that
	preserves its id, name, properties, behaviorClass override, and
	connections (see FBNode>>convertTo:). Answers the new node. aNode ends
	up fully detached and unreferenced; there is nothing further to clean up
	on it.

	Under FluxBase-Soil the node, its transitions and the flow are Soil
	clusters of their own, and the conversion holds: the new node is a new
	record, the flow and the repointed transitions are written again, and the
	old node's record stays in the database with nothing referring to it (Soil's
	offline garbage collection can remove it). Writing needs no markDirty: the
	flow and the transitions are changed through their proxies. What it does
	not reach are flow instances: an instance keeps the node it waits on, in
	its activation and in the token it parked, and cannot resume once the flow
	hands out another node for it. Convert only nodes no instance is waiting
	on."
	| newNode |
	(aNode isIdenticalTo: (nodesMap at: aNode id ifAbsent: [ nil ]))
		ifFalse: [ FBNodeNotFound signal: 'node is not managed by this flow' ].
	newNode := aNode convertTo: aClass.
	nodesMap at: newNode id put: newNode.
	(aNode isIdenticalTo: start) ifTrue: [ start := newNode ].
	self reportStructureChange.
	^ newNode
]

{ #category : 'copying' }
FBFlow >> copyGraph [
	"Answer a new flow of my class with a copy of my graph, see #copyGraphInto:"

	^ self copyGraphInto: self class new
]

{ #category : 'copying' }
FBFlow >> copyGraphInto: aFlow [
	"Fill aFlow, which must have no nodes, with a copy of my graph and answer it. Every node and transition is a new object with the id of the one it is a copy of. The order of my nodes, and of the incoming and outgoing transitions of each node, is kept: gateways and #first depend on it. aFlow also gets my name and the copy of my start. Nothing of me is changed.

	The nodes are connected directly and not through #addOutgoing:, which checks for cycles and appends in the order of the calls. The copies are found in dictionaries that compare with #=, which for nodes and transitions is #isIdenticalTo:, so that a graph holding database proxies copies too."

	| nodeCopies transitionCopies copyOfTransition |
	aFlow nodes isEmpty ifFalse: [ FBFlowNotEmpty signal: 'a graph can only be copied into a flow without nodes' ].
	nodeCopies := Dictionary new.
	transitionCopies := Dictionary new.
	copyOfTransition := [ :transition |
		transitionCopies at: transition ifAbsentPut: [
			transition copy
				source: (nodeCopies at: transition source);
				target: (nodeCopies at: transition target);
				yourself ] ].
	self nodes do: [ :each |
		| nodeCopy |
		nodeCopy := each copy.
		nodeCopies at: each put: nodeCopy.
		aFlow addNode: nodeCopy ].
	self nodes do: [ :each |
		(nodeCopies at: each)
			setIncoming: (each incoming collect: copyOfTransition);
			setOutgoing: (each outgoing collect: copyOfTransition) ].
	start ifNotNil: [ aFlow start: (nodeCopies at: start) ].
	aFlow name: name.
	^ aFlow
]

{ #category : 'private' }
FBFlow >> draftedWorkflow [
	"the workflow whose draft I am, or nil. The flow of a version has a #version and answers nil without asking its workflow"

	(version isNil and: [ workflow notNil ]) ifFalse: [ ^ nil ].
	^ (self isIdenticalTo: workflow draft) ifTrue: [ workflow ]
]

{ #category : 'accessing' }
FBFlow >> end [
	start ifNil: [ Error signal: 'Cannot find end without a start node being present' ].
	^ start findEnd
]

{ #category : 'accessing' }
FBFlow >> endNodes [
	^ self nodes select: [ :each | each isKindOf: FBEndEvent ]
]

{ #category : 'initialization' }
FBFlow >> initialize [ 
	super initialize.
	nodesMap := OrderedDictionary new
]

{ #category : 'testing' }
FBFlow >> isIdenticalTo: anObject [

	"What is no Object is a stand-in for another object, such as a database proxy, and decides for itself."
	^ self == anObject or: [ 
		  (anObject class includesBehavior: Object) not and: [ 
			  anObject isIdenticalTo: self ] ]
]

{ #category : 'accessing' }
FBFlow >> name [

	^ name
]

{ #category : 'accessing' }
FBFlow >> name: anObject [

	name := anObject.
	self reportStructureChange
]

{ #category : 'instance creation' }
FBFlow >> newInstance [
	^ FBFlowInstance new 
		flow: self
]

{ #category : 'instance creation' }
FBFlow >> newSubFlowInstance [
	"Answer the instance a sub flow call runs (FBSubFlowBehavior>>execute). A workflow answers one too, see FBWorkflow>>newSubFlowInstance"

	^ self newInstance
]

{ #category : 'as yet unclassified' }
FBFlow >> nodeWithId: aString [ 
	^ self 
		nodeWithId: aString  
		ifAbsent: [ FBNodeNotFound signal: 'Node with id ', aString asString, ' not found' ]
]

{ #category : 'as yet unclassified' }
FBFlow >> nodeWithId: aString ifAbsent: aBlock [
	^ nodesMap 
		at: aString 
		ifAbsent: aBlock
]

{ #category : 'accessing' }
FBFlow >> nodeWithName: aString [ 
	^ nodesMap values 
		detect: [ :each | each name = aString ]
		ifNone: [ nil ]
]

{ #category : 'accessing' }
FBFlow >> nodes [
	^ nodesMap values
]

{ #category : 'removing' }
FBFlow >> removeAllNodes [
	"Leave me without nodes and without a start node. The removed nodes stay attached to each other, they are dropped as a whole."

	nodesMap := OrderedDictionary new.
	start := nil.
	self reportStructureChange
]

{ #category : 'removing' }
FBFlow >> removeNode: aNode [ 
	aNode detach.
	self basicRemoveNode: aNode
]

{ #category : 'private' }
FBFlow >> reportSettingChangeAt: aNode [
	"a setting of aNode, one of my nodes, or of a transition leaving it changed. Only a draft has a workflow to tell"

	self draftedWorkflow ifNotNil: [ :drafted | drafted draftChangedAt: aNode ]
]

{ #category : 'private' }
FBFlow >> reportStructureChange [
	"my graph changed. Only a draft has a workflow to tell"

	self draftedWorkflow ifNotNil: [ :drafted | drafted draftChanged ]
]

{ #category : 'accessing' }
FBFlow >> start [
	"A start node made on first reading is no change of my graph, so nothing is reported: reading a draft must not mark it changed"

	^ start ifNil: [ 
		start := FBStartEvent named: #start.
		start setFlow: self.
		nodesMap at: start id put: start.
		start ]
]

{ #category : 'accessing' }
FBFlow >> start: aFBStartEvent [ 
	aFBStartEvent flow: self.
	start := aFBStartEvent.
	self reportStructureChange
]

{ #category : 'accessing' }
FBFlow >> transitionClass [ 
	^ self class transitionClass 
]

{ #category : 'querying' }
FBFlow >> transitionWithId: aString [ 
	^ self 
		transitionWithId: aString 
		ifAbsent: [ FBTransitionNotFound signal: 'transition with id ', aString asString, ' not found' ]
]

{ #category : 'querying' }
FBFlow >> transitionWithId: aString ifAbsent: aBlock [
	nodesMap do: [ :node | 
		node outgoing 
			detect: [ :each | each id = aString ]
			ifFound: [ :transition | ^ transition ] ].
	^ aBlock value
]

{ #category : 'accessing' }
FBFlow >> validate [
	(FBTopologicalSorter new
			nodes: nodesMap values;
		isAcyclic)
		ifFalse: [ FBFlowIsCyclic signal: 'cycle detected'].
	self nodes do: [ :node |
		((node isKindOf: FBSplitGateway) and: [ node outgoing size < 2 ])
			ifTrue: [ FBGatewayMissingBranches signal: 'split gateway ''', node name asString, ''' needs at least 2 outgoing transitions' ].
		((node isKindOf: FBMergeGateway) and: [ node incoming size < 2 ])
			ifTrue: [ FBGatewayMissingBranches signal: 'merge gateway ''', node name asString, ''' needs at least 2 incoming transitions' ] ]
]

{ #category : 'validating' }
FBFlow >> validateAsSubFlow [
	"A sub flow call takes the value of the end node as its result, so there must be exactly one."

	self endNodes size = 1
		ifFalse: [ FBSubFlowInvalidTarget signal: 'sub flow must have exactly one end node, got ', self endNodes size printString ]
]

{ #category : 'accessing' }
FBFlow >> version [
	"the FBFlowVersion whose flow I am, or nil: a draft, like any flow outside a workflow, has none"

	^ version
]

{ #category : 'accessing' }
FBFlow >> version: aFBFlowVersion [
	version := aFBFlowVersion
]

{ #category : 'accessing' }
FBFlow >> workflow [
	"the FBWorkflow I am the draft of or a version flow of, or nil"

	^ workflow
]

{ #category : 'accessing' }
FBFlow >> workflow: aFBWorkflow [
	workflow := aFBWorkflow
]
