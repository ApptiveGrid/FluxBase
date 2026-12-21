"
Waiting and resuming across a database: an instance that waits is written, read back in a new transaction, and resumed there. The wait node, the token that is parked for it and the address of the waiting spot all come out of the database as what Soil makes of them, proxies for the nodes, and the resume has to find them all the same.
"
Class {
	#name : 'FBSoilWaitingTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilWaitingTest >> flowWithAParkingTransition [
	"start -> trigger -> end, where the trigger task goes on only when it is triggered from outside: the strand parks on its way into it, and what is suspended is the transition, not a node"

	| start |
	start := FBStartEvent new.
	(start addOutgoingNode: (FBTriggerTask named: 'trigger')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilWaitingTest >> flowWithAWait [
	"start -> wait -> after -> end"

	| start wait |
	start := FBStartEvent new.
	wait := start addOutgoingNode: (FBSoilTestWait named: 'wait').
	(wait addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBSoilWaitingTest >> testADictionaryWithNodesAsKeysFindsThemAfterLoading [
	"the identity hash of an object is not stored: a node has another one after it was loaded. A Dictionary that is keyed by nodes - FBBaseExecutor>>suspendedTokens is one - can only work if it is rehashed when it is read, which Soil does as far as this test goes"

	| flow map wait |
	flow := self flowWithAWait.
	wait := self nodeNamed: 'wait' in: flow.
	map := Dictionary new.
	map at: wait put: #found.
	self store: flow at: #flow.
	self store: map at: #map.
	self commitAndReload.

	map := self fetch: #map.
	wait := self nodeNamed: 'wait' in: (self fetch: #flow).
	self assert: map size equals: 1.
	self assert: (map at: wait ifAbsent: [ nil ]) equals: #found.
	self assert: (map at: map keys first ifAbsent: [ nil ]) equals: #found
]

{ #category : 'tests' }
FBSoilWaitingTest >> testAParkedTransitionIsResumedAfterLoading [
	"the other shape of a wait: what is suspended is a transition, which is a cluster of its own as well. Its token is found through the transition the flow hands out, and the address resumes it"

	| instance executor transition token |
	instance := self flowWithAParkingTransition newInstance.
	instance executeWith: 1.
	self assert: instance suspended size equals: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #waiting.
	executor := instance executor.
	transition := (self nodeNamed: 'trigger' in: instance flow) incoming first.
	self assert: (instance suspended first isKindOf: FBTransition).
	self assert: (instance suspended first isIdenticalTo: transition).
	token := executor tokenForSuspended: transition satisfying: [ :each | true ].
	self assert: token notNil.
	self assert: (executor tokenForSuspended: instance suspended first satisfying: [ :each | true ]) equals: token.
	self assert: (instance signal: instance openWaitingEntries first correlationId with: 7).
	instance execute.
	self assert: instance state equals: #done.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done
]

{ #category : 'tests' }
FBSoilWaitingTest >> testASignalByItsAddressResumesTheWaitAfterLoading [
	"the address of a waiting spot is what a form or a callback outside the image holds: it is written with the instance and has to lead to the wait after loading"

	| instance correlationId |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	correlationId := instance openWaitingEntries first correlationId.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance openWaitingEntries size equals: 1.
	self assert: instance openWaitingEntries first correlationId equals: correlationId.
	self assert: (instance signal: correlationId with: 7).
	instance execute.
	self assert: instance state equals: #done.
	self deny: (instance signal: correlationId with: 8).
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done.
	self assert: instance openWaitingEntries isEmpty
]

{ #category : 'tests' }
FBSoilWaitingTest >> testAWaitingInstanceResumesAfterLoading [

	| instance wait |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	wait := instance suspended first.
	self assert: wait name equals: 'wait'.
	instance resumeWaitingAt: wait with: 7.
	instance execute.
	self assert: instance state equals: #done.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done.
	self assert: instance suspended isEmpty.
	self assert: (instance activations detect: [ :each | each node name = 'after' ]) state equals: #done
]

{ #category : 'tests' }
FBSoilWaitingTest >> testTheTokenOfAWaitIsFoundThroughTheLoadedNode [
	"FBBaseExecutor>>suspendedTokens holds the tokens that are parked for a node, with the node as key. After loading, the key is what was stored and the node that is asked for is the one the flow hands out: the lookup has to find the token from either"

	| instance executor wait suspended token |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	executor := instance executor.
	suspended := instance suspended first.
	wait := self nodeNamed: 'wait' in: instance flow.
	token := executor tokenForSuspended: wait satisfying: [ :each | true ].
	self assert: token notNil.
	self assert: (executor tokenForSuspended: suspended satisfying: [ :each | true ]) notNil.
	self assert: (executor tokenForSuspended: suspended satisfying: [ :each | true ]) equals: token.
	self assert: (executor takeTokenForSuspended: wait) equals: token.
	self assert: (executor takeTokenForSuspended: wait) isNil
]

{ #category : 'tests' }
FBSoilWaitingTest >> testTheTokenOfAWaitIsTheOneTheActivationStandsOn [
	"the resume goes on with the token that was parked: the activation that was waiting reads #done afterwards, its token is not waiting any more, and a second resume of the same node finds nothing"

	| instance wait activation |
	instance := self flowWithAWait newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	wait := self nodeNamed: 'wait' in: instance flow.
	activation := instance activations detect: [ :each | each node name = 'wait' ].
	self assert: activation state equals: #waiting.
	self assert: activation token isWaiting.
	instance resumeWaitingAt: wait with: 7.
	self deny: activation token isWaiting.
	self assert: activation state equals: #done.
	self should: [ instance resumeWaitingAt: wait with: 8 ] raise: FBNodeNotWaiting
]
