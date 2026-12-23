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
FBRewindTest >> activationsOf: aName in: anInstance [
	^ anInstance activations select: [ :each | each node name = aName ]
]

{ #category : 'private' }
FBRewindTest >> assertEachNodeHasOneActivation: anInstance [
	| nodes |
	nodes := anInstance activations collect: [ :each | each node ].
	self assert: nodes asIdentitySet size equals: nodes size
]

{ #category : 'private' }
FBRewindTest >> assertFinished: anInstance [
	self assert: anInstance state equals: #done.
	self assert: anInstance suspended isEmpty.
	self assert: anInstance openWaitingEntries isEmpty.
	self assert: (self joinStatesOf: anInstance) isEmpty.
	self assert: (anInstance events count: [ :each | each isKindOf: FBFlowInstanceEnded ]) equals: 1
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
FBRewindTest >> assertRewindingTheArrival: aSymbol [
	"rewind the join activation itself, the #first or the #last arrival: no branch runs
	again, the join releases once more"

	| runs instance rewound |
	runs := Dictionary new.
	instance := (self twoStepsAndOneFork: runs) newInstance.
	instance executeWith: 'x'.
	rewound := (self activationsOf: 'join' in: instance) perform: aSymbol.

	instance rewindTo: rewound.

	self assert: (self activationsOf: 'join' in: instance) size equals: 1.
	self assert: (self activationsOf: 'after' in: instance) isEmpty.
	self assert: (self joinStatesOf: instance) first arrived size equals: 1.
	instance execute.
	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 1 1 2 ).
	self assert: (self received: runs) equals: #( 'x a1 l11 l21' 'x a1 r1' ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2.
	self assert: (self activationsOf: 'after' in: instance) size equals: 1
]

{ #category : 'private' }
FBRewindTest >> countingTask: aName into: aDictionary [
	"a task that counts its runs in aDictionary and produces its input plus one"

	^ (FBPluggableTask named: aName) block: [ :act |
		  aDictionary at: aName put: (aDictionary at: aName ifAbsent: [ 0 ]) + 1.
		  act value: act argument + 1 ]
]

{ #category : 'private' }
FBRewindTest >> decidedChoice: runs [
	"a deferred choice between two waits, merging into 'after'; 'first' won"

	| start choice merge instance entry |
	start := FBStartEvent new.
	choice := start addOutgoingNode: (FBDeferredChoice named: 'choice').
	merge := self join: (FBSimpleMerge named: 'merge') after: runs.
	(choice addOutgoingNode: (self waitNamed: 'first')) --> merge.
	(choice addOutgoingNode: (self waitNamed: 'second')) --> merge.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 'x'.
	entry := instance openWaitingEntries detect: [ :each | each token node name = 'first' ].
	self assert: (instance signal: entry correlationId with: 'one').
	instance execute.
	self assert: instance state equals: #done.
	^ instance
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
FBRewindTest >> forkOf: someBranches after: runs [
	"start -> 'a' -> AND split -> someBranches -> AND join -> 'after' -> end"

	| start split |
	start := FBStartEvent new.
	split := (start addOutgoingNode: (self step: 'a' into: runs)) addOutgoingNode: (FBAndSplit named: 'split').
	self split: split into: someBranches joining: (self join: (FBAndJoin named: 'join') after: runs).
	^ FBFlow new start: start
]

{ #category : 'private' }
FBRewindTest >> join: aJoin after: runs [
	"aJoin -> a step 'after' that records what it got -> end"

	(aJoin addOutgoingNode: ((FBPluggableTask named: 'after') block: [ :act |
			  | count |
			  count := (runs at: 'after' ifAbsent: [ 0 ]) + 1.
			  runs at: 'after' put: count.
			  (runs at: 'received' ifAbsentPut: [ OrderedCollection new ]) add: act argument.
			  act value: 'after#' , count printString ])) addOutgoingNode: FBEndEvent new.
	^ aJoin
]

{ #category : 'private' }
FBRewindTest >> joinStatesOf: anInstance [
	^ (anInstance instVarNamed: 'joinStates') ifNil: [ #() ] ifNotNil: [ :states | states values ]
]

{ #category : 'private' }
FBRewindTest >> nodeNamed: aString in: anInstance [
	^ anInstance flow nodes detect: [ :each | each name = aString ]
]

{ #category : 'private' }
FBRewindTest >> received: runs [
	"what the step behind the join got the last time, without the keys it is filed under"

	^ (runs at: 'received') last values asSortedCollection asArray
]

{ #category : 'private' }
FBRewindTest >> signal: anInstance with: aValue [
	self assert: (anInstance signal: anInstance openWaitingEntries first correlationId with: aValue).
	anInstance execute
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

{ #category : 'private' }
FBRewindTest >> split: aSplit into: someBranches joining: aJoin [
	"aSplit -> each of the branches, its nodes one behind the other -> aJoin. Answers
	aSplit"

	someBranches do: [ :branch |
		(branch inject: aSplit into: [ :previous :node | previous addOutgoingNode: node ]) --> aJoin ].
	^ aSplit
]

{ #category : 'private' }
FBRewindTest >> step: aName into: runs [
	"a task that counts its runs and appends its name and that count to its input"

	^ (FBPluggableTask named: aName) block: [ :act |
		  | count |
		  count := (runs at: aName ifAbsent: [ 0 ]) + 1.
		  runs at: aName put: count.
		  act value: act argument , ' ' , aName , count printString ]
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
FBRewindTest >> testRefusesToRewindACancelledBranchButNotTheOtherOne [
	"the pass counts the cancelled branch as never coming, a step of it run again would
	not be waited for"

	| runs instance |
	runs := Dictionary new.
	instance := (self
		             forkOf: {
				             { (self step: 'l' into: runs). (self waitNamed: 'left wait') }.
				             { (self step: 'r' into: runs). (self waitNamed: 'right wait') } }
		             after: runs) newInstance.
	instance executeWith: 'x'.
	instance cancelStrand: (self activationOf: 'left wait' in: instance) token.

	self assertRefusesToRewind: instance to: (self activationOf: 'l' in: instance).
	self assertRefusesToRewind: instance to: (self activationOf: 'left wait' in: instance).
	instance rewindTo: (self activationOf: 'r' in: instance).
	instance execute.
	self signal: instance with: 'W'.
	self assertFinished: instance.
	self assert: (runs at: 'r') equals: 2.
	self assert: (runs at: 'after') equals: 1.
	self assert: (self received: runs) equals: #( 'W' )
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
FBRewindTest >> testRefusesToRewindTheLoserOfADeferredChoice [
	| instance |
	instance := self decidedChoice: Dictionary new.

	self assertRefusesToRewind: instance to: (self activationOf: 'second' in: instance)
]

{ #category : 'tests' }
FBRewindTest >> testRewindingABranchThatEndedBesideAStuckJoin [
	"the instance ended with one branch waiting at the join for good, and its state with
	it. Run again, the other branch now goes to the join and finds the arrival there"

	| runs open start split gateway join instance |
	runs := Dictionary new.
	open := false.
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	join := self join: (FBAndJoin named: 'join') after: runs.
	gateway := split addOutgoingNode: (FBExclusiveGateway named: 'gateway').
	gateway --> (join when: [ :x | open ]).
	gateway --> ((self step: 'dead end' into: runs) when: [ :x | open not ]).
	(split addOutgoingNode: (self step: 'r' into: runs)) --> join.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 'x'.
	self assert: instance hasEnded.
	self assert: (runs at: 'after' ifAbsent: [ 0 ]) equals: 0.
	open := true.

	instance rewindTo: (self activationOf: 'gateway' in: instance).

	self assert: (self joinStatesOf: instance) first arrived size equals: 1.
	instance execute.
	self assertFinished: instance.
	self assert: (runs at: 'r') equals: 1.
	self assert: (runs at: 'after') equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingABranchWhileTheFlowWaitsBehindTheJoin [
	"the instance is still running, so the released join state is still there and has to
	be opened again"

	| runs start split join instance address |
	runs := Dictionary new.
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	join := FBAndJoin named: 'join'.
	self
		split: split
		into: {
				{ self step: 'l' into: runs }.
				{ self step: 'r' into: runs } }
		joining: join.
	((join addOutgoingNode: ((FBPluggableTask named: 'after') block: [ :act |
			   runs at: 'after' put: (runs at: 'after' ifAbsent: [ 0 ]) + 1.
			   act value: act argument ])) addOutgoingNode: (self waitNamed: 'wait'))
		addOutgoingNode: FBEndEvent new.
	instance := (FBFlow new start: start) newInstance.
	instance initialValue: 'x'.
	instance execute.
	self assert: instance state equals: #waiting.
	self assert: (self joinStatesOf: instance) first released.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'l' in: instance).

	self deny: (self joinStatesOf: instance) first released.
	self deny: (instance signal: address correlationId with: 'late').
	self assert: (self activationsOf: 'after' in: instance) isEmpty.
	self assert: (self activationsOf: 'wait' in: instance) isEmpty.
	instance execute.
	self assert: (runs at: 'after') equals: 2.
	self assert: (runs at: 'r') equals: 1.
	self assert: (self activationsOf: 'after' in: instance) size equals: 1.
	self signal: instance with: 'W'.
	self assertFinished: instance
]

{ #category : 'tests' }
FBRewindTest >> testRewindingABranchWhileTheOtherStillWaits [
	| runs instance |
	runs := Dictionary new.
	instance := (self waitingFork: runs) newInstance.
	instance executeWith: 'x'.
	self assert: instance state equals: #waiting.

	instance rewindTo: (self activationOf: 'l2' in: instance).

	self assert: (self joinStatesOf: instance) first arrived isEmpty.
	self assert: (self joinStatesOf: instance) first lastArrival isNil.
	instance execute.
	self assert: instance state equals: #waiting.
	self assert: (self joinStatesOf: instance) first arrived size equals: 1.
	self assert: (self activationsOf: 'after' in: instance) isEmpty.

	self signal: instance with: 'W'.

	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 2 1 1 ).
	self assert: (self received: runs) equals: #( 'W' 'x a1 l11 l22' )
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
FBRewindTest >> testRewindingAStepOfTheWaitingBranch [
	| runs instance address |
	runs := Dictionary new.
	instance := (self waitingFork: runs) newInstance.
	instance executeWith: 'x'.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'r' in: instance).

	self assert: instance suspended isEmpty.
	self deny: (instance signal: address correlationId with: 'late').
	instance execute.
	self assert: instance suspended size equals: 1.
	self assert: instance openWaitingEntries size equals: 1.
	self assert: (self joinStatesOf: instance) first arrived size equals: 1.
	self signal: instance with: 'W'.
	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 1 2 1 ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingATakenBranchOfAMultiChoice [
	"two of three branches taken: the join, an OR join, waits for two again"

	| runs start split join instance |
	runs := Dictionary new.
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBMultiChoiceGateway named: 'choice').
	join := self join: (FBOrJoin named: 'join') after: runs.
	split --> ((self step: 'l' into: runs) when: [ :x | true ]) --> join.
	split --> ((self step: 'r' into: runs) when: [ :x | true ]) --> join.
	split --> ((self step: 'no' into: runs) when: [ :x | false ]) --> join.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 'x'.
	self assertFinished: instance.

	instance rewindTo: (self activationOf: 'l' in: instance).
	instance execute.

	self assertFinished: instance.
	self assert: (runs at: 'l') equals: 2.
	self assert: (runs at: 'r') equals: 1.
	self assert: (runs includesKey: 'no') not.
	self assert: (runs at: 'after') equals: 2.
	self assert: (self received: runs) equals: #( 'x l2' 'x r1' )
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
FBRewindTest >> testRewindingBeforeAJoinThatNoSplitOpened [
	| runs start instance |
	runs := Dictionary new.
	start := FBStartEvent new.
	(start addOutgoingNode: (self step: 'a' into: runs)) --> (self join: (FBAndJoin named: 'join') after: runs).
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 'x'.

	instance rewindTo: (self activationOf: 'a' in: instance).
	instance execute.

	self assert: instance state equals: #done.
	self assert: (self joinStatesOf: instance) isEmpty.
	self assert: (runs at: 'a') equals: 2.
	self assert: (self activationsOf: 'join' in: instance) size equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBeforeTheSplitRunsTheWholePassAgain [
	| runs instance |
	runs := Dictionary new.
	instance := (self twoStepsAndOneFork: runs) newInstance.
	instance executeWith: 'x'.

	2 timesRepeat: [
		instance rewindTo: (self activationOf: 'a' in: instance).
		self assert: (self joinStatesOf: instance) isEmpty.
		self assert: (self activationsOf: 'join' in: instance) isEmpty.
		instance execute.
		self assertFinished: instance ].

	self assert: (#( 'a' 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 3 3 3 3 3 ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2.
	self assert: (self activationsOf: 'after' in: instance) size equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBeforeTheSplitWhileABranchWaitsForgetsThePass [
	| runs instance old address |
	runs := Dictionary new.
	instance := (self waitingFork: runs) newInstance.
	instance executeWith: 'x'.
	old := (self joinStatesOf: instance) first split.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'a' in: instance).

	self assert: (self joinStatesOf: instance) isEmpty.
	self deny: (instance signal: address correlationId with: 'late').
	instance execute.
	self assert: (self joinStatesOf: instance) size equals: 1.
	self deny: (self joinStatesOf: instance) first split identicalTo: old.
	self signal: instance with: 'W'.
	self assertFinished: instance.
	self assert: (runs at: 'after') equals: 1.
	self assert: (self activationsOf: 'join' in: instance) size equals: 2
]

{ #category : 'tests' }
FBRewindTest >> testRewindingBehindAJoinRunsOnlyWhatFollows [
	"the join handed on to the enclosing pass, so what follows it is linear again"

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
FBRewindTest >> testRewindingInsideTheInnerOfTwoNestedPasses [
	| runs start split inner innerJoin outerJoin instance |
	runs := Dictionary new.
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'outer split').
	inner := split addOutgoingNode: (FBAndSplit named: 'inner split').
	innerJoin := FBAndJoin named: 'inner join'.
	outerJoin := self join: (FBAndJoin named: 'outer join') after: runs.
	self
		split: inner
		into: {
				{ self step: 'i1' into: runs }.
				{ self step: 'i2' into: runs } }
		joining: innerJoin.
	(innerJoin addOutgoingNode: ((FBPluggableTask named: 'between') block: [ :act |
			  runs at: 'between' put: (runs at: 'between' ifAbsent: [ 0 ]) + 1.
			  act value: 'between#' , (runs at: 'between') printString , ' ' , act argument values asSortedCollection asArray printString ]))
		--> outerJoin.
	(split addOutgoingNode: (self step: 'b' into: runs)) --> outerJoin.
	instance := (FBFlow new start: start) newInstance.
	instance executeWith: 'x'.
	self assertFinished: instance.

	instance rewindTo: (self activationOf: 'i1' in: instance).

	self assert: (self joinStatesOf: instance) size equals: 2.
	self assert: ((self joinStatesOf: instance) allSatisfy: [ :each | each released not and: [ each arrived size = 1 ] ]).
	instance execute.
	self assertFinished: instance.
	self assert: (#( 'i1' 'i2' 'between' 'b' 'after' ) collect: [ :each | runs at: each ]) equals: #( 2 1 2 1 2 ).
	self assert: (self received: runs) equals: #( 'between#2 #(''x i12'' ''x i21'')' 'x b1' ).
	#( 'i1' 'i2' 'between' 'b' 'after' ) do: [ :each | self assert: (self activationsOf: each in: instance) size equals: 1 ].
	#( 'inner join' 'outer join' ) do: [ :each | self assert: (self activationsOf: each in: instance) size equals: 2 ]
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
FBRewindTest >> testRewindingOneBranchRunsItTheJoinAndWhatFollowsAgain [
	| runs instance |
	runs := Dictionary new.
	instance := (self twoStepsAndOneFork: runs) newInstance.
	instance executeWith: 'x'.
	self assertFinished: instance.

	instance rewindTo: (self activationOf: 'l2' in: instance).

	self assert: (self activationsOf: 'join' in: instance) size equals: 1.
	self assert: (self activationsOf: 'after' in: instance) isEmpty.
	self assert: instance pending size equals: 1.
	self assert: (self joinStatesOf: instance) size equals: 1.
	self deny: (self joinStatesOf: instance) first released.
	self assert: (self joinStatesOf: instance) first arrived size equals: 1.
	self assert: (self joinStatesOf: instance) first lastArrival identicalTo: (self activationOf: 'join' in: instance).
	self assert: (self activationOf: 'join' in: instance) value equals: 'x a1 r1'.

	instance execute.

	self assertFinished: instance.
	self assert: (#( 'a' 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 1 2 1 2 ).
	self assert: (self received: runs) equals: #( 'x a1 l11 l22' 'x a1 r1' ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2.
	#( 'a' 'l1' 'l2' 'r' 'after' ) do: [ :each | self assert: (self activationsOf: each in: instance) size equals: 1 ]
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheBranchThatArrivedFirstTakesWhatTheJoinReleased [
	"the join went on from the other branch, which stays: what follows hangs on it"

	| runs instance last |
	runs := Dictionary new.
	instance := (self twoStepsAndOneFork: runs) newInstance.
	instance executeWith: 'x'.
	last := (self activationsOf: 'join' in: instance) last.

	instance rewindTo: (self activationOf: 'r' in: instance).

	self assert: (self activationsOf: 'join' in: instance) asArray equals: { last }.
	self assert: (self activationsOf: 'after' in: instance) isEmpty.
	self assert: last value equals: 'x a1 l11 l21'.

	instance execute.

	self assertFinished: instance.
	self assert: (#( 'a' 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 1 1 2 2 ).
	self assert: (self received: runs) equals: #( 'x a1 l11 l21' 'x a1 r2' ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2.
	self assert: (self activationsOf: 'after' in: instance) size equals: 1
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheFirstArrivalAtAJoin [
	self assertRewindingTheArrival: #first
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
FBRewindTest >> testRewindingTheLastArrivalAtAJoin [
	self assertRewindingTheArrival: #last
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheSameBranchTwice [
	"once after the other with a run between, then twice in a row"

	| runs instance |
	runs := Dictionary new.
	instance := (self twoStepsAndOneFork: runs) newInstance.
	instance executeWith: 'x'.

	instance rewindTo: (self activationOf: 'l2' in: instance).
	instance execute.
	instance rewindTo: (self activationOf: 'l2' in: instance).
	instance execute.

	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 3 1 3 ).

	instance rewindTo: (self activationOf: 'l2' in: instance).
	instance rewindTo: (self activationOf: 'l1' in: instance).
	self assert: instance pending size equals: 1.
	instance execute.

	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 2 4 1 4 ).
	self assert: (self received: runs) equals: #( 'x a1 l12 l24' 'x a1 r1' ).
	self assert: (self activationsOf: 'join' in: instance) size equals: 2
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

{ #category : 'tests' }
FBRewindTest >> testRewindingTheWaitingActivationOfABranch [
	| runs instance address |
	runs := Dictionary new.
	instance := (self waitingFork: runs) newInstance.
	instance executeWith: 'x'.
	address := instance openWaitingEntries first.

	instance rewindTo: (self activationOf: 'wait' in: instance).

	self deny: (instance signal: address correlationId with: 'late').
	instance execute.
	self assert: instance suspended size equals: 1.
	self assert: (self activationsOf: 'wait' in: instance) size equals: 1.
	self signal: instance with: 'W'.
	self assertFinished: instance.
	self assert: (#( 'l1' 'l2' 'r' 'after' ) collect: [ :each | runs at: each ]) equals: #( 1 1 1 1 ).
	self assert: (self received: runs) equals: #( 'W' 'x a1 l11 l21' )
]

{ #category : 'tests' }
FBRewindTest >> testRewindingTheWinnerOfADeferredChoice [
	| runs instance |
	runs := Dictionary new.
	instance := self decidedChoice: runs.

	instance rewindTo: (self activationOf: 'first' in: instance).
	instance execute.

	self assert: instance suspended size equals: 1.
	self signal: instance with: 'again'.
	self assertFinished: instance.
	self assert: (runs at: 'after') equals: 2.
	self assert: (runs at: 'received') last equals: 'again'.
	self assert: (instance events count: [ :each | each isKindOf: FBDeferredChoiceDecided ]) equals: 1
]

{ #category : 'private' }
FBRewindTest >> twoStepsAndOneFork: runs [
	"'l1' -> 'l2' beside 'r'"

	^ self
		  forkOf: {
				  { (self step: 'l1' into: runs). (self step: 'l2' into: runs) }.
				  { self step: 'r' into: runs } }
		  after: runs
]

{ #category : 'private' }
FBRewindTest >> waitNamed: aString [
	^ FBExternalWait new
		  condition: [ :each | false ];
		  name: aString;
		  yourself
]

{ #category : 'private' }
FBRewindTest >> waitingFork: runs [
	"'l1' -> 'l2' beside 'r' -> 'wait'"

	^ self
		  forkOf: {
				  { (self step: 'l1' into: runs). (self step: 'l2' into: runs) }.
				  { (self step: 'r' into: runs). (self waitNamed: 'wait') } }
		  after: runs
]
