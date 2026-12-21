"
What is shared and what is copied when an instance is written. FluxBase-Soil makes every node, transition and flow a cluster of its own, so what points to them holds a reference; without it every instance carries a copy of the graph. These tests write two instances of one flow and look at what comes back: one flow, and the nodes the instance refers to are the nodes of that flow.

The flow is not stored by itself in these tests, only through the instances, as in a database that stores nothing but instances: it is the class that makes it a cluster, not an entry in the root.
"
Class {
	#name : 'FBSoilSharingTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilSharingTest >> flowWithAWait [
	"start -> wait -> end"

	| start |
	start := FBStartEvent new.
	(start addOutgoingNode: (FBSoilTestWait named: 'wait')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilSharingTest >> storeTwoWaitingInstancesOf: aFlow [

	| first second |
	first := aFlow newInstance.
	first executeWith: 1.
	second := aFlow newInstance.
	second executeWith: 2.
	self store: first at: #first.
	self store: second at: #second.
	self commitAndReload
]

{ #category : 'tests' }
FBSoilSharingTest >> testAFlowThatWasKeptOverACommitIsWrittenAgain [
	"documents a trap, not a wish: a transaction knows the clusters it has written or read, and no others. A flow that is held in a variable over a commitAndReload is not known to the new transaction, so the instance that refers to it writes it again as a cluster of its own - the graph is in the database twice and the two instances do not share it. An instance made from the flow a loaded instance holds writes no graph, see the test after this one"

	| flow first second firstRecords |
	flow := self flowWithAWait.
	first := flow newInstance.
	first executeWith: 1.
	self store: first at: #first.
	self commitAndReload.
	firstRecords := self recordCount - 1.

	second := flow newInstance.
	second executeWith: 2.
	self store: second at: #second.
	self commitAndReload.

	self assert: self recordCount - 1 equals: 2 * firstRecords.
	self deny: ((self fetch: #first) flow isIdenticalTo: (self fetch: #second) flow)
]

{ #category : 'tests' }
FBSoilSharingTest >> testAnInstanceWrittenAgainKeepsSharingItsFlow [

	| first second |
	self storeTwoWaitingInstancesOf: self flowWithAWait.

	first := self fetch: #first.
	first resumeWaitingAt: first suspended first with: 7.
	first execute.
	self commitAndReload.

	first := self fetch: #first.
	second := self fetch: #second.
	self assert: first state equals: #done.
	self assert: second state equals: #waiting.
	self assert: (first flow isIdenticalTo: second flow)
]

{ #category : 'tests' }
FBSoilSharingTest >> testTheNodesOfAnActivationAreTheNodesOfTheFlow [

	| instance wait |
	self storeTwoWaitingInstancesOf: self flowWithAWait.

	instance := self fetch: #first.
	wait := self nodeNamed: 'wait' in: instance flow.
	self assert: ((instance activations detect: [ :each | each node name = 'wait' ]) node isIdenticalTo: wait).
	self assert: (instance suspended first isIdenticalTo: wait).
	self assert: (transaction objectIdOf: instance suspended first) equals: (transaction objectIdOf: wait)
]

{ #category : 'tests' }
FBSoilSharingTest >> testTheSecondInstanceOfALoadedFlowWritesNoGraph [
	"the second instance is made from the flow the first one holds after loading, and what it adds to the database is the instance and nothing of the graph"

	| first second afterFirst afterSecond |
	first := self flowWithAWait newInstance.
	first executeWith: 1.
	self store: first at: #first.
	self commitAndReload.
	afterFirst := self recordCount.

	second := (self fetch: #first) flow newInstance.
	second executeWith: 2.
	self store: second at: #second.
	self commitAndReload.
	afterSecond := self recordCount.

	self assert: afterSecond - afterFirst equals: 1.
	self assert: ((self fetch: #first) flow isIdenticalTo: (self fetch: #second) flow)
]

{ #category : 'tests' }
FBSoilSharingTest >> testTwoInstancesShareTheirFlowAfterLoading [
	"two instances, one flow: the same object, with the same object id, and not a copy for each instance"

	| first second |
	self storeTwoWaitingInstancesOf: self flowWithAWait.

	first := self fetch: #first.
	second := self fetch: #second.
	self assert: first flow isSoilProxy.
	self assert: second flow isSoilProxy.
	self assert: (first flow isIdenticalTo: second flow).
	self assert: (transaction objectIdOf: first flow) equals: (transaction objectIdOf: second flow).
	self assert: (self nodeNamed: 'wait' in: first flow) equals: (self nodeNamed: 'wait' in: second flow)
]
