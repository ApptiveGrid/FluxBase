"
FBFlow>>convertNode:toClass: replaces a node of a flow by a new node of another class. These tests do it to a flow that lives in a Soil database in which nodes, transitions and flows are clusters of their own (FluxBase-Soil): the flow is loaded, a node is converted, the transaction is committed, and everything that is checked afterwards is read in a new transaction.

What has to hold is that nothing of the flow refers to the old node any more. The old node is a record of its own now, so it is not enough that the new node is there; #allReferencesIn: walks the loaded graph from the flow and from every node and transition, and the tests look for the object id of the old node among everything that walk meets.
"
Class {
	#name : 'FBSoilConvertNodeTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilConvertNodeTest >> allReferencesIn: aFlow [
	"everything that a walk over the loaded graph holds in its hands: the flow, its start, its nodes, and of every node and transition the nodes and transitions it refers to. Not only the nodes the flow lists, because a stale reference hides in a transition or in the start"

	| found |
	found := OrderedCollection new.
	found add: aFlow.
	found add: aFlow start.
	aFlow nodes do: [ :each |
		found add: each.
		found add: each flow.
		each incoming do: [ :transition |
			found add: transition.
			found add: transition source.
			found add: transition target ].
		each outgoing do: [ :transition |
			found add: transition.
			found add: transition source.
			found add: transition target ] ].
	^ found
]

{ #category : 'asserting' }
FBSoilConvertNodeTest >> assertNothingRefersTo: anObjectId in: aFlow [

	| stale |
	stale := (self allReferencesIn: aFlow) select: [ :each | (self idOf: each) = anObjectId ].
	self assert: stale isEmpty description: 'the walk still meets the old node'
]

{ #category : 'private' }
FBSoilConvertNodeTest >> flowWithAGateway [
	"start -> before -> gateway -> after -> end"

	| start gateway |
	start := FBStartEvent new.
	gateway := (start addOutgoingNode: (FBTask named: 'before')) addOutgoingNode: (FBExclusiveGateway named: 'gateway').
	(gateway addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilConvertNodeTest >> flowWithAWait [
	"start -> before -> wait -> after -> end"

	| start wait |
	start := FBStartEvent new.
	wait := (start addOutgoingNode: (FBTask named: 'before')) addOutgoingNode: (FBSoilTestWait named: 'wait').
	(wait addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilConvertNodeTest >> idOf: anObject [
	"the object id of a node or a transition, whether the graph holds it as a proxy or as the object itself; nil for an object the transaction does not know"

	^ [ transaction objectIdOf: anObject ] on: KeyNotFound do: [ :error | nil ]
]

{ #category : 'tests' }
FBSoilConvertNodeTest >> testAConvertedNodeIsSeenByAnInstanceThatWaitsBehindIt [
	"the flow is stored only through its instance. The node that is converted lies behind the wait, so nothing of the instance has reached it yet; after the conversion the instance resumes, and its strand goes through the new node"

	| instance flow after oldId |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	flow := instance flow.
	after := self nodeNamed: 'after' in: flow.
	oldId := self idOf: after.
	flow convertNode: after toClass: FBSoilTestCountingTask.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	self assertNothingRefersTo: oldId in: instance flow.
	after := self nodeNamed: 'after' in: instance flow.
	self assert: (after isKindOf: FBSoilTestCountingTask).
	self assert: instance state equals: #waiting.
	instance resumeWaitingAt: instance suspended first with: 7.
	instance execute.
	self assert: instance state equals: #done.
	self assert: (self idOf: (instance activations detect: [ :each | each node name = 'after' ]) node) equals: (self idOf: after).
	self assert: (after isKindOf: FBSoilTestCountingTask).
	self assert: after outgoingAsked > 0.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done
]

{ #category : 'tests' }
FBSoilConvertNodeTest >> testAnInstanceResumesAfterItsWaitingNodeWasConverted [
	"a real gap, marked as the failure it is: an instance parks its token on the node it waits on and keeps that node in its activation. The conversion changes the flow and nothing of the instances, so after it the flow hands out a new node while the activation holds the old one. The signal by its address is accepted, but the executor asks the activations for the node the flow hands out (FBBaseExecutor>>activationOf:) and does not find it. Whoever converts a node has to know that no instance may be waiting on it; making the instance follow is a design decision and not part of this test"

	<expectedFailure>
	| instance flow wait |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	flow := instance flow.
	wait := self nodeNamed: 'wait' in: flow.
	flow convertNode: wait toClass: FBSoilTestWait.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: (instance signal: instance openWaitingEntries first correlationId with: 7).
	instance execute.
	self assert: instance state equals: #done
]

{ #category : 'tests' }
FBSoilConvertNodeTest >> testAnInstanceThatWaitsOnTheConvertedNodeKeepsTheOldNode [
	"records what happens, it does not wish for a result: the token of an instance is parked for the node that was waiting, and an instance holds that node as its own reference. The flow lists the new node under the id of the old one; the instance still holds the old one, in its activation and in the token it parked. The conversion does not reach into instances"

	| instance flow wait oldId |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	flow := instance flow.
	wait := self nodeNamed: 'wait' in: flow.
	oldId := self idOf: wait.
	flow convertNode: wait toClass: FBSoilTestWait.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertNothingRefersTo: oldId in: instance flow.
	self assert: instance suspended size equals: 1.
	self assert: (self idOf: instance suspended first) equals: oldId.
	self deny: (self idOf: instance suspended first) = (self idOf: (self nodeNamed: 'wait' in: instance flow))
]

{ #category : 'tests' }
FBSoilConvertNodeTest >> testConvertingAMiddleNodeRepointsItsTransitions [

	| flow gateway oldId records before after |
	self store: self flowWithAGateway at: #flow.
	self commitAndReload.

	flow := self fetch: #flow.
	gateway := self nodeNamed: 'gateway' in: flow.
	oldId := self idOf: gateway.
	records := self recordCount.
	flow convertNode: gateway toClass: FBMultiChoiceGateway.
	self commitAndReload.

	flow := self fetch: #flow.
	self assertNothingRefersTo: oldId in: flow.
	gateway := self nodeNamed: 'gateway' in: flow.
	self assert: (gateway isKindOf: FBMultiChoiceGateway).
	self assert: flow nodes size equals: 5.
	before := self nodeNamed: 'before' in: flow.
	after := self nodeNamed: 'after' in: flow.
	self assert: gateway incoming size equals: 1.
	self assert: gateway outgoing size equals: 1.
	self assert: (gateway incoming first source isIdenticalTo: before).
	self assert: (gateway outgoing first target isIdenticalTo: after).
	self assert: (before outgoing first target isIdenticalTo: gateway).
	self assert: (after incoming first source isIdenticalTo: gateway).
	self assert: (gateway flow isIdenticalTo: flow).
	self assert: gateway name equals: 'gateway'.
	"the old node was not removed from the database: its record is still there, only nothing refers to it. The new node is one record more"
	self assert: self recordCount > records.
	self assert: (transaction proxyForObjectId: oldId) name equals: 'gateway'.
	self assert: ((transaction proxyForObjectId: oldId) isMemberOf: FBExclusiveGateway)
]

{ #category : 'tests' }
FBSoilConvertNodeTest >> testConvertingTheStartReplacesTheStartOfTheFlow [

	| flow start oldId before |
	self store: self flowWithAGateway at: #flow.
	self commitAndReload.

	flow := self fetch: #flow.
	start := flow start.
	oldId := self idOf: start.
	flow convertNode: start toClass: FBTask.
	self commitAndReload.

	flow := self fetch: #flow.
	self assertNothingRefersTo: oldId in: flow.
	start := flow start.
	self assert: (start isKindOf: FBTask).
	self deny: (start isKindOf: FBStartEvent).
	self assert: (flow nodes anySatisfy: [ :each | each isIdenticalTo: start ]).
	self assert: flow nodes size equals: 5.
	self assert: start incoming isEmpty.
	before := self nodeNamed: 'before' in: flow.
	self assert: start outgoing size equals: 1.
	self assert: (start outgoing first target isIdenticalTo: before).
	self assert: (before incoming first source isIdenticalTo: start).
	self assert: (start flow isIdenticalTo: flow)
]
