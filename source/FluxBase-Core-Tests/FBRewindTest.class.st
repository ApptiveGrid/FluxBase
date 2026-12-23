"
Rewinding a flow instance to before one activation (FBFlowInstance>>rewindTo:): what is forgotten, what runs again, and what is refused.
"
Class {
	#name : 'FBRewindTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'private' }
FBRewindTest >> activationOf: aName in: anInstance [
	^ anInstance activationOfNode: (self nodeNamed: aName in: anInstance)
]

{ #category : 'private' }
FBRewindTest >> assertEachNodeHasOneActivation: anInstance [
	| nodes |
	nodes := anInstance activations collect: [ :each | each node ].
	self assert: nodes asIdentitySet size equals: nodes size
]

{ #category : 'private' }
FBRewindTest >> assertRefusesToRewind: anInstance to: anActivation [
	"refused, and nothing moved"

	| before refused |
	before := self snapshotOf: anInstance.
	refused := false.
	[ anInstance rewindTo: anActivation ]
		on: FBRewindNotSupported
		do: [ :error | refused := true ].
	self assert: refused.
	self assert: (self snapshotOf: anInstance) equals: before
]

{ #category : 'private' }
FBRewindTest >> countingTask: aName into: aDictionary [
	"a task that counts its runs in aDictionary and produces its input plus one"

	^ (FBPluggableTask named: aName) block: [ :act |
		  aDictionary at: aName put: (aDictionary at: aName ifAbsent: [ 0 ]) + 1.
		  act value: act argument + 1 ]
]

{ #category : 'private' }
FBRewindTest >> flowOf: aCollection [
	"start -> the nodes of aCollection one behind the other -> end"

	| start last |
	start := FBStartEvent new.
	last := aCollection inject: start into: [ :previous :node | previous addOutgoingNode: node ].
	last addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBRewindTest >> nodeNamed: aString in: anInstance [
	^ anInstance flow nodes detect: [ :each | each name = aString ]
]

{ #category : 'private' }
FBRewindTest >> snapshotOf: anInstance [
	^ {
		  (anInstance activations collect: [ :each | { each. each state } ]) asArray.
		  (anInstance activeExecutors flatCollect: [ :each | each pending ]) asArray.
		  anInstance suspended asArray.
		  anInstance openWaitingEntries asArray.
		  anInstance events size }
]

{ #category : 'tests' }
FBRewindTest >> testAnEndedInstanceEndsAgainExactlyOnce [
	| instance |
	instance := (self flowOf: { self countingTask: 'a' into: Dictionary new }) newInstance.
	instance executeWith: 1.
	self assert: instance hasEnded.

	instance rewindTo: (self activationOf: 'a' in: instance).

	self deny: instance hasEnded.
	self deny: (instance events anySatisfy: [ :each | each isKindOf: FBFlowInstanceEnded ]).
	instance execute.
	self assert: instance hasEnded.
	self assert: (instance events count: [ :each | each isKindOf: FBFlowInstanceEnded ]) equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRefusesAForgottenActivationAndACancelledInstance [
	| instance forgotten |
	instance := (self flowOf: { self waitNamed: 'wait' }) newInstance.
	instance executeWith: 1.
	forgotten := self activationOf: 'wait' in: instance.
	instance rewindTo: forgotten.
	self assertRefusesToRewind: instance to: forgotten.

	instance execute.
	instance cancel.
	self assertRefusesToRewind: instance to: (self activationOf: 'wait' in: instance)
]

{ #category : 'tests' }
FBRewindTest >> testRefusesToRewindAJoin [
	"a join with a single incoming transition: no split, so only the join itself stands in
	the way - its state is kept beside the activation"

	| instance |
	instance := (self flowOf: {
			             (self countingTask: 'a' into: Dictionary new).
			             (FBAndJoin named: 'join') }) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.

	self assertRefusesToRewind: instance to: (self activationOf: 'join' in: instance).
	self assertRefusesToRewind: instance to: (self activationOf: 'a' in: instance)
]

{ #category : 'tests' }
FBRewindTest >> testRefusesToRewindASubFlow [
	"neither the caller across the call nor the called instance itself"

	| child start call instance |
	child := self flowOf: { self countingTask: 'inner' into: Dictionary new }.
	start := FBStartEvent new.
	call := start addOutgoingNode: FBSubFlowNode new.
	call name: 'call'.
	call subFlow: child.
	call addOutgoingNode: FBEndEvent new.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.

	self assertRefusesToRewind: instance to: (self activationOf: 'call' in: instance).
	self assertRefusesToRewind: instance to: (instance activationOfNode: instance start).
	self
		assertRefusesToRewind: instance subFlowInstances first
		to: (self activationOf: 'inner' in: instance subFlowInstances first)
]

{ #category : 'tests' }
FBRewindTest >> testRefusesToRewindAcrossAParallelNode [
	| start fork instance |
	start := FBStartEvent new.
	fork := (start addOutgoingNode: (self countingTask: 'a' into: Dictionary new))
		        addOutgoingNode: (FBParallelNode named: 'fork').
	((fork addOutgoingNode: ((FBPluggableTask named: 'body') block: [ :act | act value: act argument ]))
		 addOutgoingNode: (FBParallelJoinNode named: 'scope join'))
		addOutgoingNode: FBEndEvent new.
	instance := (FBFlow new start: start) newInstance.
	instance initialValue: 0.
	instance executeWith: #( 1 2 ).
	self assert: instance state equals: #done.

	self assertRefusesToRewind: instance to: (self activationOf: 'fork' in: instance).
	self assertRefusesToRewind: instance to: (instance activationOfNode: instance start)
]

{ #category : 'tests' }
FBRewindTest >> testRefusesToRewindAcrossASplit [
	| start split instance |
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	split addOutgoingNode: (self waitNamed: 'left').
	split addOutgoingNode: (self waitNamed: 'right').
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 1.

	self assertRefusesToRewind: instance to: (self activationOf: 'split' in: instance).
	self assertRefusesToRewind: instance to: (self activationOf: 'left' in: instance).
	self assertRefusesToRewind: instance to: (instance activationOfNode: instance start)
]

{ #category : 'tests' }
FBRewindTest >> testRewindingAFinishedFlowRunsTheStepAndItsSuccessorsAgain [
	| runs instance taken rewound |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             (self countingTask: 'b' into: runs).
			             (self countingTask: 'c' into: runs) }) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	rewound := self activationOf: 'b' in: instance.

	taken := instance rewindTo: rewound.

	self assert: (taken includes: rewound token).
	self assert: (taken allSatisfy: [ :each | each isCancelled ]).
	self assert: rewound state equals: #cancelled.
	self assert: instance activations size equals: 2. "start and a"
	self assert: instance pending size equals: 1.
	self assert: instance pending first transition target identicalTo: (self nodeNamed: 'b' in: instance).
	self assert: instance state equals: #running.
	self deny: instance hasEnded.

	instance execute.

	self assert: instance state equals: #done.
	self assert: instance activations size equals: 5.
	self assertEachNodeHasOneActivation: instance.
	self assert: (runs at: 'a') equals: 1.
	self assert: (runs at: 'b') equals: 2.
	self assert: (runs at: 'c') equals: 2.
	self assert: (self activationOf: 'b' in: instance) argument equals: 2.
	self assert: (self activationOf: 'c' in: instance) value equals: 4
]

{ #category : 'tests' }
FBRewindTest >> testRewindingATriggeredStepWaitsForTheTriggerAgain [
	"a node that requires a trigger is not run again by itself: its transition is parked
	as it was before the trigger came"

	| runs instance address |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             ((FBTriggerTask named: 'trigger') block: [ :act | act value: act argument ]).
			             (self countingTask: 'c' into: runs) }) newInstance.
	instance executeWith: 1.
	self assert: (instance signal: instance openWaitingEntries first correlationId with: 10).
	instance execute.
	self assert: instance state equals: #done.

	instance rewindTo: (self activationOf: 'trigger' in: instance).

	self assert: instance state equals: #waiting.
	self assert: instance pending isEmpty.
	self assert: instance suspended size equals: 1.
	self assert: instance openWaitingEntries size equals: 1.
	address := instance openWaitingEntries first.
	self assert: (instance signal: address correlationId with: 20).
	instance execute.
	self assert: instance state equals: #done.
	self assertEachNodeHasOneActivation: instance.
	self assert: (self activationOf: 'c' in: instance) argument equals: 20.
	self assert: (runs at: 'a') equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingAnErroredStepClearsTheError [
	| runs broken instance |
	runs := Dictionary new.
	broken := true.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             ((FBPluggableTask named: 'b') block: [ :act |
					              broken ifTrue: [ FBError signal: 'broken' ].
					              act value: act argument ]).
			             (self countingTask: 'c' into: runs) }) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #error.
	broken := false.

	instance rewindTo: (self activationOf: 'b' in: instance).

	self deny: instance hasErrors.
	instance execute.
	self assert: instance state equals: #done.
	self assert: instance hasEnded.
	self assert: (runs at: 'a') equals: 1.
	self assert: (runs at: 'c') equals: 1.
	self assert: (self activationOf: 'b' in: instance) argument equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBehindAJoinRunsOnlyWhatFollows [
	"the join handed on to the enclosing pass, so what follows it is linear again. Its
	branches are not: their tokens carry the split"

	| runs start split join instance |
	runs := Dictionary new.
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	join := FBAndJoin named: 'join'.
	(split addOutgoingNode: (self countingTask: 'left' into: runs)) --> join.
	(split addOutgoingNode: (self countingTask: 'right' into: runs)) --> join.
	(join addOutgoingNode: ((FBPluggableTask named: 'after') block: [ :act |
			  runs at: 'after' put: (runs at: 'after' ifAbsent: [ 0 ]) + 1.
			  act value: act argument ])) addOutgoingNode: FBEndEvent new.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 1.

	self assertRefusesToRewind: instance to: (self activationOf: 'left' in: instance).
	instance rewindTo: (self activationOf: 'after' in: instance).
	instance execute.

	self assert: instance state equals: #done.
	self assert: (runs at: 'after') equals: 2.
	self assert: (runs at: 'left') equals: 1.
	self assert: (self activationOf: 'after' in: instance) argument size equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBehindAParkedTransitionUnmarksTheParkingStep [
	"the transition-shaped wait: the step before the trigger is rewound while the
	transition behind it is parked"

	| runs instance address |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             (FBTriggerTask named: 'trigger') }) newInstance.
	instance executeWith: 1.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'a' in: instance).

	self assert: instance suspended isEmpty.
	self assert: instance openWaitingEntries isEmpty.
	self deny: (instance signal: address correlationId with: 7).
	instance execute.
	self assert: instance suspended size equals: 1.
	self assert: instance openWaitingEntries size equals: 1.
	self assert: (runs at: 'a') equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBehindAWaitTakesTheWaitAndItsAddress [
	| runs instance address waiting |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             (self countingTask: 'b' into: runs).
			             (self waitNamed: 'wait') }) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	address := instance openWaitingEntries first.
	waiting := self activationOf: 'wait' in: instance.

	instance rewindTo: (self activationOf: 'a' in: instance).

	self assert: instance suspended isEmpty.
	self assert: instance openWaitingEntries isEmpty.
	self assert: waiting state equals: #cancelled.
	self deny: (instance signal: address correlationId with: 7).

	instance execute.

	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self assert: instance openWaitingEntries size equals: 1.
	self deny: instance openWaitingEntries first correlationId equals: address correlationId.
	self assertEachNodeHasOneActivation: instance.
	self assert: (runs at: 'a') equals: 2.
	self assert: (runs at: 'b') equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingIsRecordedWithoutCancellationEvents [
	| instance token |
	instance := (self flowOf: { self waitNamed: 'wait' }) newInstance.
	instance executeWith: 1.
	token := (self activationOf: 'wait' in: instance) token.

	instance rewindTo: (self activationOf: 'wait' in: instance).

	self assert: (instance events count: [ :each | each isKindOf: FBStrandRewound ]) equals: 1.
	self assert: (instance events detect: [ :each | each isKindOf: FBStrandRewound ]) tokenId equals: token id.
	self deny: (instance events anySatisfy: [ :each | each isKindOf: FBNodeActivationCancelled ]).
	self deny: (instance events anySatisfy: [ :each | each isKindOf: FBStrandCancelled ])
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheImpliedEndOfADeadEnd [
	| start instance end |
	start := FBStartEvent new.
	start addOutgoingNode: (self countingTask: 'a' into: Dictionary new).
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 1.
	end := instance activations last.
	self assert: end node class equals: FBEndEvent.

	instance rewindTo: end.

	instance execute.
	self assert: instance state equals: #done.
	self assert: instance activations size equals: 3
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheStartRunsTheWholeFlowWithTheInitialValue [
	| runs instance |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             (self countingTask: 'b' into: runs) }) newInstance.
	instance executeWith: 5.

	instance rewindTo: (instance activationOfNode: instance start).

	self assert: instance activations isEmpty.
	self assert: instance pending size equals: 1.
	instance execute.
	self assert: instance state equals: #done.
	self assert: (runs at: 'a') equals: 2.
	self assert: (runs at: 'b') equals: 2.
	self assert: (self activationOf: 'a' in: instance) argument equals: 5.
	self assert: (self activationOf: 'b' in: instance) value equals: 7.
	self assert: (instance events count: [ :each | each isKindOf: FBFlowInstanceStarted ]) equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheWaitingActivationItself [
	| runs instance address |
	runs := Dictionary new.
	instance := (self flowOf: {
			             (self countingTask: 'a' into: runs).
			             (self waitNamed: 'wait') }) newInstance.
	instance executeWith: 1.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'wait' in: instance).

	self assert: instance suspended isEmpty.
	self deny: (instance signal: address correlationId with: 7).
	instance execute.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self assert: instance openWaitingEntries size equals: 1.
	self assert: (self activationOf: 'wait' in: instance) argument equals: 2.
	self assert: (runs at: 'a') equals: 1.
	self assert: (instance signal: instance openWaitingEntries first correlationId with: 7).
	instance execute.
	self assert: instance state equals: #done
]

{ #category : 'private' }
FBRewindTest >> waitNamed: aString [
	^ FBExternalWait new
		  condition: [ :each | false ];
		  name: aString;
		  yourself
]
