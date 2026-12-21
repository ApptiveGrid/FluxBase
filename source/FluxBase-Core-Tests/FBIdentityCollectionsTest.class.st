"
Documents the collections of FluxBase-Core that hold nodes and transitions as elements or keys, and that they find an object through its stand-in - a Soil proxy, here FBTestForwardingProxy and FBTestIdentityProxy - as well as the object itself. The two that used to be identity collections (FBBaseExecutor>>#suspendedTokens, a Dictionary now, and the visited set in FBParallelExecutor>>#scopeJoinNode, a Set now) do not find a proxy without the change. The others compare with #= and were proxy-proof since FBNode>>#= and FBTransition>>#= ask #isIdenticalTo:; their tests guard that.

A queue that an older store wrote carries an IdentityDictionary in #suspendedTokens. It is read as it is and keeps comparing by identity until the executor builds a new one; see #testAnIdentityDictionaryFromAnOlderStoreKeepsComparingByIdentity.
"
Class {
	#name : 'FBIdentityCollectionsTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'private' }
FBIdentityCollectionsTest >> proxyClassesDo: aBlock [

	"Evaluate aBlock with each of the two proxy classes."
	{ 
		FBTestForwardingProxy.
		FBTestIdentityProxy } do: aBlock
]

{ #category : 'private' }
FBIdentityCollectionsTest >> runLoopDoing: aBlock [

	"Run start -> fork -> body -> join -> after -> end over two values, evaluating aBlock with the activation of the body for each of them. Answers the instance."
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
	^ instance
]

{ #category : 'private' }
FBIdentityCollectionsTest >> suspendedExecutor [

	"The executor of a parallel scope in which the one transition behind the body is suspended twice, once per iteration, each time with a token of its own."
	| start fork body trigger flow instance |
	start := FBStartEvent new.
	fork := start addOutgoingNode: (FBParallelNode named: 'fork').
	body := fork addOutgoingNode: ((FBPluggableTask named: 'body') block: [ :act | act value: act argument ]).
	trigger := body addOutgoingNode: (FBTriggerTask named: 'trigger').
	trigger addOutgoingNode: FBEndEvent new.
	flow := FBFlow new start: start.
	instance := flow newInstance.
	instance executeWith: #( 10 20 ).
	^ instance activeExecutors detect: [ :each | each suspended notEmpty ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testAnIdentityDictionaryFromAnOlderStoreKeepsComparingByIdentity [

	"A stored executor carries an IdentityDictionary. Nothing converts it on the way in: it keeps answering what it answered, the object by itself and nothing through a proxy, and stays an IdentityDictionary."
	| executor node token old |
	executor := FBBaseExecutor new.
	node := FBTask named: 'task'.
	token := FBToken new.
	old := IdentityDictionary new.
	old at: node put: (OrderedCollection with: token).
	executor instVarNamed: 'suspendedTokens' put: old.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (executor tokenForSuspended: node satisfying: [ :each | true ]) == token.
		self assert: (executor tokenForSuspended: (proxyClass on: node) satisfying: [ :each | true ]) isNil ].
	self assert: (executor instVarNamed: 'suspendedTokens') class equals: IdentityDictionary.
	self assert: (executor takeTokenForSuspended: node) == token.
	self assert: (executor instVarNamed: 'suspendedTokens') isEmpty.
	self assert: (executor instVarNamed: 'suspendedTokens') class equals: IdentityDictionary
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testAnUnsetSuspendedTokensStaysUnsetWhenAsked [

	"An executor stored before #suspendedTokens existed has none; asking neither makes one (a read must not write) nor fails."
	| executor node |
	executor := FBBaseExecutor new.
	node := FBTask named: 'task'.
	self assert: (executor instVarNamed: 'suspendedTokens') isNil.
	self assert: (executor tokenForSuspended: node satisfying: [ :each | true ]) isNil.
	self assert: (executor takeTokenForSuspended: node) isNil.
	self deny: (executor hasTokenIn: FBScope new).
	self assert: (executor instVarNamed: 'suspendedTokens') isNil
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testCollectNodesVisitorCollectsANodeReachedThroughAProxyOnce [

	"FBCollectNodesVisitor>>#nodes is a Set over #=."
	| start hub left right join end flow |
	self proxyClassesDo: [ :proxyClass | 
		start := FBStartEvent new.
		hub := start addOutgoingNode: (FBTask named: 'hub').
		left := hub addOutgoingNode: (FBTask named: 'left').
		right := hub addOutgoingNode: (FBTask named: 'right').
		join := left addOutgoingNode: (FBTask named: 'join').
		right addOutgoing: (FBTransition source: right target: join).
		end := join addOutgoingNode: FBEndEvent new.
		right outgoing first instVarNamed: #target put: (proxyClass on: join).
		flow := FBFlow new start: start.
		self assert: (FBCollectNodesVisitor new visit: flow; nodes) size equals: 6 ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testCollectionNeighborsInFindsEveryNodeOnceThroughProxies [

	"FBNode>>#collectionNeighborsIn: asks the collection #includes:, an OrderedCollection or a Set over #=."
	| start hub left right join |
	self proxyClassesDo: [ :proxyClass | 
		start := FBStartEvent new.
		hub := start addOutgoingNode: (FBTask named: 'hub').
		left := hub addOutgoingNode: (FBTask named: 'left').
		right := hub addOutgoingNode: (FBTask named: 'right').
		join := left addOutgoingNode: (FBTask named: 'join').
		right addOutgoing: (FBTransition source: right target: join).
		right outgoing first instVarNamed: #target put: (proxyClass on: join).
		join incoming last instVarNamed: #source put: (proxyClass on: right).
		{ OrderedCollection new. Set new } do: [ :collection | 
			start collectionNeighborsIn: collection.
			self assert: collection size equals: 5 ] ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testIncomingAndOutgoingFindAProxyOfTheirTransition [

	"incoming and outgoing are OrderedCollections, asked #includes: by #addOutgoing:."
	| hub task transition |
	hub := FBTask named: 'hub'.
	task := hub addOutgoingNode: (FBTask named: 'task').
	transition := hub outgoing first.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (hub outgoing includes: (proxyClass on: transition)).
		self assert: (task incoming includes: (proxyClass on: transition)).
		self assert: (hub outgoing indexOf: (proxyClass on: transition)) equals: 1.
		"adding a transition that is there already, behind a proxy, adds nothing"
		hub addOutgoing: (proxyClass on: transition).
		self assert: hub outgoing size equals: 1.
		self assert: task incoming size equals: 1 ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testJoinStateIsFoundByAProxyOfTheJoin [

	"FBFlowInstance>>#joinStates is keyed by an Array of the join and the split pass."
	| start join flow instance state |
	start := FBStartEvent new.
	join := start addOutgoingNode: (FBParallelJoinNode named: 'join').
	join addOutgoingNode: FBEndEvent new.
	flow := FBFlow new start: start.
	instance := flow newInstance.
	state := instance joinStateFor: join split: nil.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (instance joinStateFor: (proxyClass on: join) split: nil) == state.
		self assert: (instance instVarNamed: 'joinStates') size equals: 1 ].
	"and the other way round"
	instance := flow newInstance.
	self proxyClassesDo: [ :proxyClass | 
		instance := flow newInstance.
		state := instance joinStateFor: (proxyClass on: join) split: nil.
		self assert: (instance joinStateFor: join split: nil) == state.
		self assert: (instance instVarNamed: 'joinStates') size equals: 1 ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testParallelExecutorMapFindsTheActivationOfAProxiedTransition [

	"FBParallelExecutor>>#newActivation: caches the activation per transition in a Dictionary over #=."
	| executor transition activation size |
	executor := nil.
	self runLoopDoing: [ :act | executor := act executor ].
	transition := (executor instVarNamed: #map) keys first.
	activation := executor newActivation: transition.
	size := (executor instVarNamed: #map) size.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (executor newActivation: (proxyClass on: transition)) == activation.
		self assert: (executor instVarNamed: #map) size equals: size ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testScopeJoinNodeVisitsANodeReachedThroughAProxyOnce [

	"FBParallelExecutor>>#scopeJoinNode remembers the nodes it has visited. A node that the fork reaches twice, once behind a proxy, is visited once; without that the walk goes over it again (and, in a loop of proxies, never ends). The walk puts the nodes into associations (#->); only a proxy that answers that itself (FBTestAssociatingProxy) reaches the set as a proxy."
	| start fork task join executor |
	{ FBTestForwardingProxy. FBTestIdentityProxy. FBTestAssociatingProxy } do: [ :proxyClass | 
		start := FBStartEvent new.
		fork := start addOutgoingNode: (FBParallelNode named: 'fork').
		task := fork addOutgoingNode: FBTestCountingTask new.
		fork addOutgoing: (FBTransition source: fork target: task).
		fork outgoing last instVarNamed: #target put: (proxyClass on: task).
		join := task addOutgoingNode: (FBParallelJoinNode named: 'join').
		join addOutgoingNode: FBEndEvent new.
		executor := FBParallelExecutor new.
		executor instVarNamed: #node put: fork.
		task resetOutgoingAsked.
		self assert: executor scopeJoinNode == join.
		self assert: task outgoingAsked equals: 1 ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testSuspendedFindsAndRemovesAProxy [

	"FBBaseExecutor>>#suspended is an OrderedCollection, asked #includes: and #remove: over #=."
	| executor node |
	node := FBTask named: 'task'.
	self proxyClassesDo: [ :proxyClass | 
		executor := FBBaseExecutor new.
		executor addWaiting: node.
		self assert: (executor suspended includes: (proxyClass on: node)).
		executor suspended remove: (proxyClass on: node).
		self assert: executor suspended isEmpty.
		executor addWaiting: (proxyClass on: node).
		self assert: (executor suspended includes: node).
		executor suspended remove: node.
		self assert: executor suspended isEmpty ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testSuspendedTokenIsFoundThroughAProxyOfTheSuspendedObject [

	| executor suspension tokens |
	executor := self suspendedExecutor.
	suspension := executor suspended first.
	self proxyClassesDo: [ :proxyClass | 
		self assert: (executor tokenForSuspended: (proxyClass on: suspension) satisfying: [ :each | true ]) notNil.
		self assert: (executor tokenForSuspended: (proxyClass on: suspension) satisfying: [ :each | true ]) == (executor tokenForSuspended: suspension satisfying: [ :each | true ]) ].
	"taken through the proxy, oldest first, one token per suspension, and the key goes with the last one"
	tokens := OrderedCollection new.
	tokens add: (executor takeTokenForSuspended: (FBTestIdentityProxy on: suspension)).
	tokens add: (executor takeTokenForSuspended: (FBTestForwardingProxy on: suspension)).
	self assert: (tokens allSatisfy: [ :each | each notNil ]).
	self assert: tokens asSet size equals: 2.
	self assert: (executor takeTokenForSuspended: (FBTestIdentityProxy on: suspension)) isNil.
	self assert: (executor instVarNamed: 'suspendedTokens') isEmpty
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testSuspensionsAddedThroughANodeAndItsProxyShareOneQueue [

	| executor node first second |
	node := FBTask named: 'task'.
	first := FBToken new.
	second := FBToken new.
	self proxyClassesDo: [ :proxyClass | 
		executor := FBBaseExecutor new.
		executor addWaiting: node withToken: first.
		executor addWaiting: (proxyClass on: node) withToken: second.
		self assert: (executor instVarNamed: 'suspendedTokens') size equals: 1.
		self assert: (executor instVarNamed: 'suspendedTokens') class equals: Dictionary.
		self assert: (executor takeTokenForSuspended: node) == first.
		self assert: (executor takeTokenForSuspended: (proxyClass on: node)) == second.
		self assert: (executor instVarNamed: 'suspendedTokens') isEmpty ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testTopologicalSorterSeesACycleThroughProxies [

	| start a b back sorter |
	self proxyClassesDo: [ :proxyClass | 
		start := FBStartEvent new.
		a := start addOutgoingNode: (FBTask named: 'a').
		b := a addOutgoingNode: (FBTask named: 'b').
		back := FBTransition source: (proxyClass on: b) target: (proxyClass on: a).
		b outgoing add: back.
		a incoming add: back.
		sorter := FBTopologicalSorter new nodes: { start. (proxyClass on: a). b }.
		self assert: sorter hasCycle ]
]

{ #category : 'tests' }
FBIdentityCollectionsTest >> testTopologicalSorterSortsThroughProxies [

	| start hub left right join end sorter |
	self proxyClassesDo: [ :proxyClass | 
		start := FBStartEvent new.
		hub := start addOutgoingNode: (FBTask named: 'hub').
		left := hub addOutgoingNode: (FBTask named: 'left').
		right := hub addOutgoingNode: (FBTask named: 'right').
		join := left addOutgoingNode: (FBTask named: 'join').
		right addOutgoing: (FBTransition source: right target: join).
		end := join addOutgoingNode: FBEndEvent new.
		right outgoing first instVarNamed: #source put: (proxyClass on: right).
		right outgoing first instVarNamed: #target put: (proxyClass on: join).
		sorter := FBTopologicalSorter new nodes: { start. hub. (proxyClass on: left). right. (proxyClass on: join). end }.
		self deny: sorter hasCycle ]
]
