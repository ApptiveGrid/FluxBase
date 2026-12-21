"
Cancelling across a database: a strand of a split that waits is cancelled in a loaded instance, and so is a whole instance. What the cancellation takes out of the instance - the suspension, the address of the waiting spot, the token - has to be gone after the next write, what it leaves has to go on.
"
Class {
	#name : 'FBSoilCancelTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilCancelTest >> cancelledEventsOf: anInstance [

	^ anInstance events select: [ :each | each isKindOf: FBNodeActivationCancelled ]
]

{ #category : 'private' }
FBSoilCancelTest >> flowSplittingIntoTwoWaits [
	"start -> split -> a (waits) -> end, split -> b (waits) -> end: two strands that never join"

	| start split |
	start := FBStartEvent new.
	split := start addOutgoingNode: (FBAndSplit named: 'split').
	split --> (FBSoilTestWait named: 'a') --> FBEndEvent new.
	split --> (FBSoilTestWait named: 'b') --> FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBSoilCancelTest >> testCancellingALoadedInstanceTakesEveryStrandWithIt [

	| instance |
	instance := self flowSplittingIntoTwoWaits newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	instance cancel.
	self assert: instance state equals: #cancelled.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #cancelled.
	self assert: instance isCancelled.
	self assert: instance suspended isEmpty.
	self assert: instance openWaitingEntries isEmpty.
	self assert: (instance activations select: [ :each | each state = #cancelled ]) size equals: 2
]

{ #category : 'tests' }
FBSoilCancelTest >> testCancellingAStrandOfALoadedInstanceLeavesTheOtherOne [

	| instance entry |
	instance := self flowSplittingIntoTwoWaits newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	entry := instance openWaitingEntries detect: [ :each | each waitingNode name = 'a' ].
	self assert: (instance cancelStrand: entry token) size equals: 1.
	self assert: instance suspended size equals: 1.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #waiting.
	self assert: instance suspended size equals: 1.
	self assert: instance suspended first name equals: 'b'.
	self assert: instance openWaitingEntries size equals: 1.
	self assert: (self cancelledEventsOf: instance) size equals: 1.
	self assert: (instance activations detect: [ :each | each node name = 'a' ]) state equals: #cancelled.
	self deny: (instance signal: entry correlationId with: 1).
	instance resumeWaitingAt: (self nodeNamed: 'b' in: instance flow) with: 2.
	instance execute.
	self assert: instance state equals: #done
]
