"
A split and its join across a database: both branches wait, and the instance is written and read back after every branch that arrives. The join keeps what has arrived in its join state, which refers to nodes and tokens, and has to count the arrivals right although everything is a loaded object by then.
"
Class {
	#name : 'FBSoilSplitJoinTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilSplitJoinTest >> flowWithTwoWaitingBranches [
	"start -> split -> a (waits) -> join, split -> b (waits) -> join -> after -> end"

	| start split a b join |
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	a := FBSoilTestWait named: 'a'.
	b := FBSoilTestWait named: 'b'.
	join := FBAndJoin named: 'join'.
	split --> a --> join.
	split --> b --> join.
	(join --> (FBTask named: 'after')) --> FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilSplitJoinTest >> hasRunAfter: anInstance [

	^ anInstance activations anySatisfy: [ :each | each node name = 'after' ]
]

{ #category : 'tests' }
FBSoilSplitJoinTest >> testTheJoinWaitsForTheLastBranchAcrossLoads [

	| instance |
	instance := self flowWithTwoWaitingBranches newInstance.
	instance executeWith: 1.
	self assert: instance suspended size equals: 2.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 2.
	instance resumeWaitingAt: (self nodeNamed: 'a' in: instance flow) with: 1.
	instance execute.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self deny: (self hasRunAfter: instance).
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self assert: instance suspended first name equals: 'b'.
	self deny: (self hasRunAfter: instance).
	instance resumeWaitingAt: (self nodeNamed: 'b' in: instance flow) with: 2.
	instance execute.
	self assert: instance state equals: #done.
	self assert: (self hasRunAfter: instance).
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done.
	self assert: ((instance activations select: [ :each | each node name = 'after' ]) size) equals: 1
]

{ #category : 'tests' }
FBSoilSplitJoinTest >> testTheOtherBranchMayArriveFirst [
	"the order of the arrivals does not matter, and neither does it that the instance was written between them"

	| instance |
	instance := self flowWithTwoWaitingBranches newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	instance resumeWaitingAt: (self nodeNamed: 'b' in: instance flow) with: 2.
	instance execute.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance suspended size equals: 1.
	self deny: (self hasRunAfter: instance).
	instance resumeWaitingAt: (self nodeNamed: 'a' in: instance flow) with: 1.
	instance execute.
	self assert: instance state equals: #done.
	self assert: (self hasRunAfter: instance)
]
