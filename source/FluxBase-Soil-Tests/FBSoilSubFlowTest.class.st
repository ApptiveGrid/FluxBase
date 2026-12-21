"
A sub flow call across a database: a parent flow calls a child flow that waits, and the parent instance is written and read back while the child waits. The parent instance holds the child instance, and the child instance holds the flow that the calling node names; both have to come back and the call has to go on after the resume.
"
Class {
	#name : 'FBSoilSubFlowTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilSubFlowTest >> childFlow [
	"start -> wait -> end"

	| start |
	start := FBStartEvent new.
	(start addOutgoingNode: (FBSoilTestWait named: 'child wait')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilSubFlowTest >> parentFlowCalling: aFlow [
	"start -> call (sub flow node) -> after -> end"

	| start call |
	start := FBStartEvent new.
	call := start addOutgoingNode: (FBSubFlowNode named: 'call').
	call subFlow: aFlow.
	(call addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'tests' }
FBSoilSubFlowTest >> testTheCallGoesOnAfterTheChildWasResumedFromALoadedInstance [

	| instance wait |
	instance := (self parentFlowCalling: self childFlow) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	self assert: instance state equals: #waiting.
	self assert: instance subFlowInstances size equals: 1.
	self assert: instance suspended size equals: 1.
	wait := instance suspended first.
	self assert: wait name equals: 'child wait'.
	instance resumeWaitingAt: wait with: 7.
	instance execute.
	self assert: instance state equals: #done.
	self commitAndReload.

	instance := self fetch: #instance.
	self assert: instance state equals: #done.
	self assert: (instance activations anySatisfy: [ :each | each node name = 'after' ])
]

{ #category : 'tests' }
FBSoilSubFlowTest >> testTheChildInstanceSharesTheFlowOfTheCallingNode [
	"the child instance and the node that calls it name one flow, and after loading they are one object, not a copy for each"

	| instance call child |
	instance := (self parentFlowCalling: self childFlow) newInstance.
	instance executeWith: 1.
	self store: instance at: #instance.
	self commitAndReload.

	instance := self fetch: #instance.
	call := self nodeNamed: 'call' in: instance flow.
	child := instance subFlowInstances first.
	self assert: (child flow isIdenticalTo: call subFlow).
	self assert: (transaction objectIdOf: child flow) equals: (transaction objectIdOf: call subFlow)
]
