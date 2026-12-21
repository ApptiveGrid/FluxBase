"
A parallel scope across a database: a loop over three values whose iterations all wait, and the instance is written and read back after each of them is resumed. The executor of the scope, its fork, its join and the scope of every token come out of the database, and the scope has to close when the last iteration arrives and not before.
"
Class {
	#name : 'FBSoilScopeTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilScopeTest >> flowLoopingOverAWait [
	"start -> fork (parallel node) -> wait -> scope join -> after -> end"

	| start fork wait join |
	start := FBStartEvent new.
	fork := start addOutgoingNode: (FBParallelNode named: 'fork').
	wait := fork addOutgoingNode: (FBSoilTestWait named: 'wait').
	join := wait addOutgoingNode: (FBParallelJoinNode named: 'scope join').
	(join addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilScopeTest >> flowWithADiamondInTheLoop [
	"start -> fork -> wait -> split -> x -> merge, split -> y -> merge -> scope join -> end: the walk from the fork to its join meets merge twice"

	| start fork wait split merge join |
	start := FBStartEvent new.
	fork := start addOutgoingNode: (FBParallelNode named: 'fork').
	wait := fork addOutgoingNode: (FBSoilTestWait named: 'wait').
	split := wait addOutgoingNode: (FBAndSplit named: 'split').
	merge := FBSoilTestCountingTask named: 'merge'.
	split --> (FBTask named: 'x') --> merge.
	split --> (FBTask named: 'y') --> merge.
	join := merge addOutgoingNode: (FBParallelJoinNode named: 'scope join').
	join addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBSoilScopeTest >> testEveryIterationIsResumedFromALoadedInstance [

	| instance resumed |
	instance := self flowLoopingOverAWait newInstance.
	instance executeWith: #( 10 20 30 ).
	self assert: instance suspended size equals: 3.
	self store: instance at: #instance.
	self commitAndReload.

	resumed := 0.
	[ instance := self fetch: #instance.
	instance state = #waiting ] whileTrue: [
		self assert: instance suspended size equals: 3 - resumed.
		self assert: (instance signal: instance openWaitingEntries first correlationId with: resumed).
		resumed := resumed + 1.
		instance execute.
		self commitAndReload ].

	self assert: resumed equals: 3.
	self assert: instance state equals: #done.
	self assert: ((instance activations select: [ :each | each node name = 'after' ]) size) equals: 1
]

{ #category : 'tests' }
FBSoilScopeTest >> testTheScopeDoesNotCloseBeforeTheLastIterationArrives [

	| instance |
	instance := self flowLoopingOverAWait newInstance.
	instance executeWith: #( 10 20 ).
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	instance signal: instance openWaitingEntries first correlationId with: 1.
	instance execute.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self deny: (instance activations anySatisfy: [ :each | each node name = 'after' ])
]

{ #category : 'tests' }
FBSoilScopeTest >> testTheScopeJoinNodeIsFoundInALoadedGraph [
	"FBParallelExecutor>>scopeJoinNode walks the graph from its fork with a Set of what it has seen, over nodes that are proxies after loading. The join it answers is the one of the flow, and a node that two paths lead to is visited once"

	| instance executor merge |
	instance := self flowWithADiamondInTheLoop newInstance.
	instance executeWith: #( 10 20 ).
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	executor := instance activeExecutors detect: [ :each | each isKindOf: FBParallelExecutor ].
	merge := self nodeNamed: 'merge' in: instance flow.
	merge resetOutgoingAsked.

	self assert: (executor scopeJoinNode isIdenticalTo: (self nodeNamed: 'scope join' in: instance flow)).
	self assert: merge outgoingAsked equals: 1
]

{ #category : 'tests' }
FBSoilScopeTest >> testTheScopeJoinNodeOfTheLoopIsTheJoinOfTheFlow [

	| instance executor |
	instance := self flowLoopingOverAWait newInstance.
	instance executeWith: #( 10 20 ).
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	executor := instance activeExecutors detect: [ :each | each isKindOf: FBParallelExecutor ].
	self assert: (executor scopeJoinNode isIdenticalTo: (self nodeNamed: 'scope join' in: instance flow))
]
