"
Documents the places where FluxBase-Core compares a node, a transition or a flow with what it was handed, and that they ask #isIdenticalTo: rather than #== (#=). The stand-in for the real object - a Soil proxy, here FBTestForwardingProxy and FBTestIdentityProxy - is the node it stands for, on either side of the comparison. Each test puts a proxy on one side of one place; without the proxy everything is identity as before.

The places that compare with #= (FBBaseExecutor>>#activationOf: and #isCreated, FBFlowInstance>>#activationOfNode: and #parallelExecutorFrom:ifAbsent:, FBParallelExecutor>>#activationOf:) were already proxy-proof through FBNode>>#= and FBTransition>>#=, which forward to #isIdenticalTo:; their tests guard that, they do not fail without the change to #isIdenticalTo:. Where a test replaces an instance variable of the object under test with a proxy (#instVarNamed:put:) it does what loading from Soil does: the variable then holds a proxy.
"
Class {
	#name : 'FBIdentityCallSitesTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'private' }
FBIdentityCallSitesTest >> proxyClassesDo: aBlock [

	"Evaluate aBlock with each of the two proxy classes."
	{ 
		FBTestForwardingProxy.
		FBTestIdentityProxy } do: aBlock
]

{ #category : 'private' }
FBIdentityCallSitesTest >> runLoopDoing: aBlock [

	"Run start -> fork -> body -> join -> after -> end over two values, evaluating aBlock with the activation of the body for each of them. Answers the instance, the fork and the join."
	| start fork body join after flow instance |
	start := FBStartEvent new.
	fork := start addOutgoingNode: (FBParallelNode named: 'fork').
	body := fork addOutgoingNode: ((FBPluggableTask named: 'body') block: [ :act | 
		aBlock value: act.
		act value: act argument ]).
	join := body addOutgoingNode: (FBParallelJoinNode named: 'join').
	after := join addOutgoingNode: ((FBPluggableTask named: 'after') block: [ :act | act value: act argument ]).
	after addOutgoingNode: FBEndEvent new.
	flow := FBFlow new start: start.
	instance := flow newInstance.
	instance executeWith: #( 1 2 ).
	^ { 
		  instance.
		  fork.
		  join }
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testActivationOfAnswersTheActivationOfAProxiedNode [

	"FBBaseExecutor>>#activationOf: and FBFlowInstance>>#activationOfNode: compare with #=, which was proxy-proof already"
	| start task flow instance activation |
	start := FBStartEvent new.
	task := (FBPluggableTask named: 'task') block: [ :act | act value: act argument ].
	start --> task --> FBEndEvent new.
	flow := FBFlow new start: start.
	instance := flow newInstance.
	instance executeWith: 1.
	activation := instance rootExecutor activationOf: task.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (instance rootExecutor activationOf: (proxyClass on: task)) == activation.
		self assert: (instance activationOfNode: (proxyClass on: task)) == activation.
		"and the activation itself holding the proxy"
		activation node: (proxyClass on: task).
		[ 
		self assert: (instance rootExecutor activationOf: task) == activation.
		self assert: (instance activationOfNode: task) == activation ] ensure: [ activation node: task ] ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testConvertNodeAcceptsAProxyOfItsNode [

	| start task flow converted |
	self proxyClassesDo: [ :proxyClass | 
		start := FBStartEvent new.
		task := FBTask named: 'task'.
		start --> task --> FBEndEvent new.
		flow := FBFlow new start: start.
		converted := flow convertNode: (proxyClass on: task) toClass: FBTask.
		self assert: converted class equals: FBTask.
		self assert: (flow nodeWithId: task id) == converted.
		self deny: (flow nodes anySatisfy: [ :each | each == task ]).
		"the start node is replaced by its conversion, too"
		converted := flow convertNode: (proxyClass on: start) toClass: FBStartEvent.
		self assert: flow start == converted ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testConvertNodeRefusesAProxyOfAForeignNode [

	| orphan |
	orphan := FBTask named: 'orphan'.
	self proxyClassesDo: [ :proxyClass | 
		self
			should: [ FBFlow new convertNode: (proxyClass on: orphan) toClass: FBTask ]
			raise: FBNodeNotFound ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testIsCreatedWhenTheFlowStartIsAProxy [

	"FBBaseExecutor>>#isCreated compares with #=, which was proxy-proof already"
	| start flow instance |
	start := FBStartEvent new.
	start --> FBEndEvent new.
	self proxyClassesDo: [ :proxyClass | 
		flow := FBFlow new start: start.
		instance := flow newInstance.
		instance initializeExecutor.
		flow instVarNamed: #start put: (proxyClass on: start).
		self assert: instance executor isCreated ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testParallelExecutorFromFindsTheExecutorOfAProxiedFork [

	"FBFlowInstance>>#parallelExecutorFrom:ifAbsent: compares with #=, which was proxy-proof already"
	| found fork |
	found := OrderedCollection new.
	fork := nil.
	self runLoopDoing: [ :act | 
		| executor |
		executor := act executor.
		fork := executor node.
		self proxyClassesDo: [ :proxyClass | 
			found add: ((act flowInstance parallelExecutorFrom: (proxyClass on: fork) ifAbsent: [ nil ]) == executor).
			executor instVarNamed: #node put: (proxyClass on: fork).
			found add: ((act flowInstance parallelExecutorFrom: fork ifAbsent: [ nil ]) == executor).
			executor instVarNamed: #node put: fork ] ].
	self assert: found isEmpty not.
	found do: [ :each | self assert: each ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testParallelExecutorKeepsItsForkActivationWhenItsNodeIsAProxy [

	"FBParallelExecutor>>#activationOf: compares with #=, which was proxy-proof already"
	| executors run fork |
	executors := OrderedCollection new.
	run := self runLoopDoing: [ :act | executors add: act executor ].
	fork := run second.
	self proxyClassesDo: [ :proxyClass | 
		| executor expected |
		executor := executors first.
		expected := executor activationOf: fork.
		executor instVarNamed: #node put: (proxyClass on: fork).
		[ self assert: (executor activationOf: fork) == expected ] ensure: [ executor instVarNamed: #node put: fork ] ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testReservationReservesAtAProxiedNode [

	| node anchor token reservation |
	node := FBTask named: 'target'.
	anchor := FBToken new.
	token := FBToken new parent: anchor; yourself.
	self proxyClassesDo: [ :proxyClass | 
		reservation := FBWaitingReservation new
			targetNode: node;
			anchorToken: anchor;
			yourself.
		self assert: (reservation reservesWaitAt: (proxyClass on: node) forToken: token).
		self deny: (reservation reservesWaitAt: (proxyClass on: (FBTask named: 'other')) forToken: token).
		reservation targetNode: (proxyClass on: node).
		self assert: (reservation reservesWaitAt: node forToken: token).
		self deny: (reservation reservesWaitAt: (FBTask named: 'other') forToken: token) ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testReservationResumesTheWaitAtAProxiedNode [

	| start link never flow instance handedOut |
	self proxyClassesDo: [ :proxyClass | 
		handedOut := OrderedCollection new.
		never := FBTriggerTask named: 'trigger'.
		start := FBStartEvent new.
		link := (FBPluggableTask named: 'link') block: [ :act | 
			handedOut add: (act flowInstance reserveWaitingSpotAt: never anchoredAt: act token).
			act value: act argument ].
		start --> link --> never --> FBEndEvent new.
		flow := FBFlow new start: start.
		instance := flow newInstance.
		instance executeWith: 1.
		self assert: instance state equals: #waiting.
		"the reservation names the node by a proxy, as it does once loaded from Soil"
		handedOut first targetNode: (proxyClass on: never).
		self assert: (instance signal: handedOut first correlationId with: 9).
		instance execute.
		self assert: instance state equals: #done ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testScopeFindsItsIterationForAProxyOfTheOwner [

	| fork root iteration inner |
	fork := FBParallelNode named: 'fork'.
	root := FBScope rootOwnedBy: nil.
	iteration := (root childOwnedBy: fork) index: 1; yourself.
	inner := iteration childOwnedBy: (FBTask named: 'sub flow call').
	self proxyClassesDo: [ :proxyClass | 
		self assert: (iteration iterationOwnedBy: (proxyClass on: fork)) == iteration.
		self assert: (inner iterationOwnedBy: (proxyClass on: fork)) == iteration.
		self assert: (root iterationOwnedBy: (proxyClass on: fork)) isNil.
		iteration ownerNode: (proxyClass on: fork).
		self assert: (iteration iterationOwnedBy: fork) == iteration.
		iteration ownerNode: fork ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testScopeJoinActivationFindsTheActivationOfAProxiedJoin [

	| executors run join |
	executors := OrderedCollection new.
	run := self runLoopDoing: [ :act | executors add: act executor ].
	join := run third.
	self proxyClassesDo: [ :proxyClass | 
		| executor activation size |
		executor := executors first.
		activation := executor scopeJoinActivation.
		size := executor activations size.
		self assert: activation node == join.
		activation node: (proxyClass on: join).
		[ 
		self assert: executor scopeJoinActivation == activation.
		self assert: executor activations size equals: size ] ensure: [ activation node: join ] ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testTheLoopOutputAtTheForkIsReadThroughAProxy [

	"FBParallelExecutor>>#lastValueOf: and #outputFor: tell the fork's own loop from a body node by comparing with the node of the executor"
	| readings |
	readings := OrderedCollection new.
	self runLoopDoing: [ :act | 
		| executor fork activation |
		executor := act executor.
		fork := executor node.
		activation := act flowInstance activations detect: [ :each | each node == fork ].
		self proxyClassesDo: [ :proxyClass | 
			| plainValue plainOutput |
			plainValue := executor lastValueOf: fork.
			plainOutput := executor outputFor: activation.
			executor instVarNamed: #node put: (proxyClass on: fork).
			readings add: { 
					plainValue.
					executor lastValueOf: fork.
					plainOutput.
					executor outputFor: activation }.
			executor instVarNamed: #node put: fork ] ].
	self assert: readings isEmpty not.
	readings do: [ :each | 
		self assert: each second equals: each first.
		self assert: each fourth equals: each third ]
]

{ #category : 'tests' }
FBIdentityCallSitesTest >> testWaitingEntryMatchesItsSuspensionThroughAProxy [

	| node other |
	node := FBTask named: 'wait'.
	other := FBTask named: 'other'.
	self proxyClassesDo: [ :proxyClass | 
		| entry |
		entry := FBWaitingEntry new suspension: node; yourself.
		self assert: (entry matchesSuspension: node).
		self assert: (entry matchesSuspension: (proxyClass on: node)).
		self deny: (entry matchesSuspension: (proxyClass on: other)).
		self deny: (entry matchesSuspension: nil).
		entry := FBWaitingEntry new suspension: (proxyClass on: node); yourself.
		self assert: (entry matchesSuspension: node).
		self deny: (entry matchesSuspension: other) ]
]
