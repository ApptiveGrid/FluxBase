"
FBFlow>>copyGraph on a flow that was read from a Soil database in which nodes, transitions and flows are clusters of their own (FluxBase-Soil). What is copied there are proxies; the copy has to be a graph of new records, stored beside the original, and the records of the original must not be written again.

A record that is written again gets a new position in its segment, so the tests compare the positions of the records of the original before and after, and count the records of the database for what the copy added.
"
Class {
	#name : 'FBSoilCopyGraphTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilCopyGraphTest >> flowWithAWaitAndAJoin [
	"start -> wait -> split -> (a, b) -> join -> end"

	| start wait split join |
	start := FBStartEvent new.
	wait := start addOutgoingNode: (FBSoilTestWait named: 'wait').
	wait propertyAt: #label put: 'waiting here'.
	split := wait addOutgoingNode: (FBAndSplit named: 'split').
	join := FBAndJoin named: 'join'.
	split --> (FBTask named: 'a') --> join.
	split --> (FBTask named: 'b') --> join.
	join addOutgoingNode: FBEndEvent new.
	^ FBFlow new
		  start: start;
		  name: 'waiting and joining';
		  yourself
]

{ #category : 'private' }
FBSoilCopyGraphTest >> objectIdsOf: aFlow [
	"the object ids of the flow, its nodes and its transitions"

	^ (self partsOf: aFlow) collect: [ :each | transaction objectIdOf: each ]
]

{ #category : 'private' }
FBSoilCopyGraphTest >> partsOf: aFlow [

	^ (OrderedCollection with: aFlow)
		  addAll: aFlow nodes;
		  addAll: (aFlow nodes flatCollect: [ :each | each outgoing ]);
		  yourself
]

{ #category : 'private' }
FBSoilCopyGraphTest >> positionsOf: someObjectIds [
	"where the current version of each record lies"

	^ someObjectIds collect: [ :each |
		  ((soil objectRepository segmentAt: each segment) locationsAt: each index upToReadVersion: nil) first ]
]

{ #category : 'tests' }
FBSoilCopyGraphTest >> testACopyOfALoadedFlowIsStoredBesideIt [

	| flow copy originalIds positions records copyIds |
	self store: self flowWithAWaitAndAJoin at: #flow.
	self commitAndReload.

	flow := self fetch: #flow.
	self assert: (flow nodes allSatisfy: [ :each | each isSoilProxy ]).
	originalIds := self objectIdsOf: flow.
	positions := self positionsOf: originalIds.
	records := self recordCount.
	copy := flow copyGraph.
	self store: copy at: #copy.
	self commitAndReload.

	self assert: self recordCount - records equals: originalIds size.
	self assert: (self positionsOf: originalIds) equals: positions.
	flow := self fetch: #flow.
	copy := self fetch: #copy.
	self assert: (self objectIdsOf: flow) equals: originalIds.
	copyIds := self objectIdsOf: copy.
	self assert: copyIds size equals: originalIds size.
	self assert: (copyIds noneSatisfy: [ :each | originalIds includes: each ]).
	self assert: (self wiringOf: copy) equals: (self wiringOf: flow).
	self assert: copy name equals: flow name.
	self assert: copy start id equals: flow start id.
	self assert: ((self nodeNamed: 'wait' in: copy) propertyAt: #label) equals: 'waiting here'.
	self assert: (copy nodes allSatisfy: [ :each | each flow isIdenticalTo: copy ])
]

{ #category : 'tests' }
FBSoilCopyGraphTest >> testAnInstanceRunsOnTheCopyAfterReload [

	| flow instance originalIds copyIds |
	self store: self flowWithAWaitAndAJoin at: #flow.
	self commitAndReload.
	self store: (self fetch: #flow) copyGraph at: #copy.
	self commitAndReload.

	instance := (self fetch: #copy) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	instance resumeWaitingAt: instance suspended first with: 7.
	instance execute.
	self assert: instance state equals: #done.
	self commitAndReload.

	instance := self fetch: #instance.
	flow := self fetch: #flow.
	originalIds := self objectIdsOf: flow.
	copyIds := self objectIdsOf: (self fetch: #copy).
	self assert: instance state equals: #done.
	instance activations do: [ :each |
		| nodeId |
		nodeId := transaction objectIdOf: each node.
		self assert: (copyIds includes: nodeId).
		self deny: (originalIds includes: nodeId) ]
]

{ #category : 'private' }
FBSoilCopyGraphTest >> wiringOf: aFlow [

	^ aFlow nodes asArray collect: [ :node |
		  {
			  node id.
			  (node incoming asArray collect: [ :each |
				   { each id. each source id. each target id } ]).
			  (node outgoing asArray collect: [ :each |
				   { each id. each source id. each target id } ]) } ]
]
