"
Tests for FBWorkflow and FBFlowVersion: a version has a number, a predecessor and a flow that is a copy of the draft, instances stay on the version they were started on, the draft can be discarded, a sub flow call of a workflow runs its current version, and a workflow stored without the state of a workflow still works.
"
Class {
	#name : 'FBWorkflowTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'asserting' }
FBWorkflowTest >> assert: aFlow copies: anotherFlow [
	"the same graph told by ids, and no node or transition in common"

	| originals |
	self assert: (self wiringOf: aFlow) equals: (self wiringOf: anotherFlow).
	originals := anotherFlow nodes asArray , (self transitionsOf: anotherFlow) asArray.
	aFlow nodes asArray , (self transitionsOf: aFlow) asArray do: [ :each |
		self deny: (originals anySatisfy: [ :original | original isIdenticalTo: each ]) ]
]

{ #category : 'private' }
FBWorkflowTest >> callerOf: aFlowOrWorkflow [
	| start call |
	start := FBStartEvent new.
	call := start addOutgoingNode: FBSubFlowNode new.
	call subFlow: aFlowOrWorkflow.
	call addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBWorkflowTest >> childFlowOfACallIn: aFlow [
	| instance |
	instance := aFlow newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	^ instance subFlowInstances first flow
]

{ #category : 'tests' }
FBWorkflowTest >> testANewWorkflowHasAnEmptyDraftAndNoVersion [
	| workflow |
	workflow := FBWorkflow new.
	self assert: workflow draft class identicalTo: FBFlow.
	self assert: workflow draft nodes isEmpty.
	self assert: workflow draft workflow identicalTo: workflow.
	self assert: workflow currentVersion isNil.
	self assert: workflow hasUnversionedChanges.
	self deny: workflow createsVersionOnDemand.
	self assert: workflow keepsVersionHistory
]

{ #category : 'tests' }
FBWorkflowTest >> testASubFlowCallOfAFlowStillRunsThatFlow [
	| child |
	child := FBFlow simpleFlow.
	self assert: ((self childFlowOfACallIn: (self callerOf: child)) isIdenticalTo: child)
]

{ #category : 'tests' }
FBWorkflowTest >> testASubFlowCallOfAVersionWithoutExactlyOneEndSignals [
	| workflow instance |
	workflow := FBWorkflow new.
	workflow draft start addOutgoingNode: (FBTask named: 'dead end').
	workflow createVersion.
	instance := (self callerOf: workflow) newInstance.
	self should: [ instance executeWith: 1 ] raise: FBSubFlowInvalidTarget.
	self assert: instance subFlowInstances isEmpty
]

{ #category : 'tests' }
FBWorkflowTest >> testASubFlowCallOfAWorkflowRunsItsCurrentVersion [
	| workflow caller |
	workflow := self workflow.
	caller := self callerOf: workflow.
	workflow createVersion.
	self assert: ((self childFlowOfACallIn: caller) isIdenticalTo: workflow currentVersion flow).
	workflow draftChanged.
	workflow createVersion.
	self assert: workflow currentVersion number equals: 2.
	self assert: ((self childFlowOfACallIn: caller) isIdenticalTo: workflow currentVersion flow)
]

{ #category : 'tests' }
FBWorkflowTest >> testASubFlowCallOfAWorkflowWithoutAVersionErrorsTheCall [

	| instance |
	instance := (self callerOf: self workflow) newInstance.
	instance executeWith: 1.
	self assert: instance hasErrors.
	self assert: instance subFlowInstances isEmpty
]

{ #category : 'tests' }
FBWorkflowTest >> testATestInstanceRunsOnTheDraft [
	| workflow instance |
	workflow := self workflow.
	instance := workflow newTestInstance.
	self assert: (instance flow isIdenticalTo: workflow draft).
	self assert: instance flow version isNil.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	self assert: workflow currentVersion isNil
]

{ #category : 'tests' }
FBWorkflowTest >> testAVersionCanBeMadeAfterTheStartOfTheDraftWasRemoved [
	"the version has a start node, so reading it later writes nothing"

	| workflow version start draftStart |
	workflow := self workflow.
	workflow draft removeNode: workflow draft start.
	workflow draftChanged.
	version := workflow createVersion.
	self deny: workflow hasUnversionedChanges.
	"the variables and not #start, which would make a new start node"
	draftStart := workflow draft instVarNamed: #start.
	start := version flow instVarNamed: #start.
	self assert: start isNotNil.
	self assert: start id equals: draftStart id.
	self deny: (start isIdenticalTo: draftStart).
	self assert: version flow copies: workflow draft
]

{ #category : 'tests' }
FBWorkflowTest >> testAVersionIsACopyThatLaterEditsDoNotReach [
	| workflow draft version wiring task added |
	workflow := self workflow.
	draft := workflow draft.
	(draft nodeWithName: 'task') propertyAt: #note put: 'before'.
	version := workflow createVersion.
	self assert: (workflow draft isIdenticalTo: draft).
	self assert: version class identicalTo: FBFlowVersion.
	self assert: version flow copies: draft.
	wiring := self wiringOf: version flow.
	task := draft nodeWithName: 'task'.
	task propertyAt: #note put: 'after'.
	added := task addOutgoingNode: (FBTask named: 'added').
	added --> (draft nodes detect: [ :each | each isKindOf: FBEndEvent ]).
	workflow draftChanged.
	self assert: (self wiringOf: version flow) equals: wiring.
	self assert: ((version flow nodeWithId: task id) propertyAt: #note) equals: 'before'.
	self assert: (version flow nodeWithId: added id ifAbsent: [ nil ]) isNil
]

{ #category : 'tests' }
FBWorkflowTest >> testAWorkflowStoredBeforeHasNoVersionAndReadingDoesNotWrite [
	"an object of a subclass stored before it became one has nil in all my instance variables and was never initialized"

	| workflow |
	workflow := FBWorkflow basicNew.
	workflow draft: FBFlow simpleFlow.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow currentVersion isNil.
	self assert: (workflow instVarNamed: #currentVersion) isNil.
	self assert: (workflow instVarNamed: #hasUnversionedChanges) isNil.
	self assert: workflow createVersion number equals: 1.
	self deny: workflow hasUnversionedChanges
]

{ #category : 'tests' }
FBWorkflowTest >> testAnInstanceStaysOnItsVersion [
	| workflow first second waiting running wait |
	workflow := self waitingWorkflow.
	first := workflow createVersion.
	waiting := workflow newInstance.
	self assert: (waiting flow isIdenticalTo: first flow).
	waiting executeWith: 2.
	self assert: waiting state equals: #waiting.
	wait := workflow draft nodes detect: [ :each | each isKindOf: FBPluggableWait ].
	wait name: 'renamed'.
	workflow draftChanged.
	second := workflow createVersion.
	running := workflow newInstance.
	self assert: (running flow isIdenticalTo: second flow).
	self assert: (waiting flow isIdenticalTo: first flow).
	self assert: waiting flow version number equals: 1.
	self assert: running flow version number equals: 2.
	waiting resumeWaitingAt: (first flow nodeWithId: wait id) with: 1.
	waiting execute.
	self assert: waiting state equals: #done.
	self assert: (waiting activations allSatisfy: [ :each |
			 (first flow nodeWithId: each node id) isIdenticalTo: each node ])
]

{ #category : 'tests' }
FBWorkflowTest >> testDiscardingTheDraftGoesBackToTheCurrentVersion [
	| workflow draft version task |
	workflow := self workflow.
	draft := workflow draft.
	version := workflow createVersion.
	task := draft nodeWithName: 'task'.
	task name: 'changed'.
	task addOutgoingNode: (FBTask named: 'added').
	workflow forgetReports.
	workflow discardDraft.
	self assert: (workflow draft isIdenticalTo: draft).
	self assert: draft workflow identicalTo: workflow.
	self assert: draft version isNil.
	self assert: draft copies: version flow.
	self assert: (draft start isIdenticalTo: (draft nodeWithId: version flow start id)).
	self deny: workflow hasUnversionedChanges.
	self assert: workflow discardCount equals: 1.
	self assert: (workflow currentVersion isIdenticalTo: version)
]

{ #category : 'tests' }
FBWorkflowTest >> testDiscardingTheDraftWithoutAVersionSignals [
	| workflow nodes |
	workflow := self workflow.
	nodes := workflow draft nodes asArray.
	self should: [ workflow discardDraft ] raise: FBWorkflowWithoutVersion.
	self assert: workflow draft nodes asArray equals: nodes.
	self assert: workflow discardCount equals: 0
]

{ #category : 'tests' }
FBWorkflowTest >> testDraftChangedAtMarksAndResetsTheTestInstanceBeforeTheNode [
	| workflow node |
	workflow := self workflow.
	workflow createVersion.
	node := workflow draft nodeWithName: 'task'.
	workflow draftChangedAt: node.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow resetNodes size equals: 1.
	self assert: (workflow resetNodes first isIdenticalTo: node).
	self assert: workflow discardCount equals: 0
]

{ #category : 'tests' }
FBWorkflowTest >> testDraftChangedMarksAndDiscardsTheTestInstance [
	| workflow |
	workflow := self workflow.
	workflow createVersion.
	self deny: workflow hasUnversionedChanges.
	self assert: workflow discardCount equals: 0.
	workflow draftChanged.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow discardCount equals: 1.
	self assert: workflow resetNodes isEmpty
]

{ #category : 'tests' }
FBWorkflowTest >> testNewInstanceWithoutAVersionSignals [
	| workflow |
	workflow := self workflow.
	self should: [ workflow newInstance ] raise: FBWorkflowWithoutVersion.
	self assert: workflow currentVersion isNil
]

{ #category : 'tests' }
FBWorkflowTest >> testOnDemandAVersionIsMadeWhenTheDraftHasChanged [
	| workflow first second |
	workflow := self workflow.
	workflow createsVersionOnDemand: true.
	first := workflow newInstance flow version.
	self assert: first number equals: 1.
	self assert: (workflow newInstance flow isIdenticalTo: first flow).
	workflow draftChanged.
	second := workflow newInstance flow version.
	self assert: second number equals: 2.
	self assert: (second previous isIdenticalTo: first).
	self assert: (workflow currentVersion isIdenticalTo: second)
]

{ #category : 'tests' }
FBWorkflowTest >> testRemoveAllNodes [
	| flow |
	flow := FBFlow simpleFlow.
	flow removeAllNodes.
	self assert: flow nodes isEmpty.
	self assert: (flow instVarNamed: #start) isNil
]

{ #category : 'tests' }
FBWorkflowTest >> testTheFlowOfAVersionHasTheClassOfTheDraft [
	"and with the class its activation class"

	| workflow instance |
	workflow := self workflow.
	self assert: workflow draft class identicalTo: FBTestFlow.
	[
	FBTestFlow activationClass: FBTestActivation.
	workflow createVersion.
	self assert: workflow currentVersion flow class identicalTo: FBTestFlow.
	instance := workflow newInstance.
	instance executeWith: 1.
	self assert: instance activations isNotEmpty.
	self assert: (instance activations allSatisfy: [ :each | each class == FBTestActivation ]) ]
		ensure: [ FBTestFlow activationClass: nil ]
]

{ #category : 'tests' }
FBWorkflowTest >> testVersionsAreNumberedAndChained [
	| workflow first second before |
	workflow := self workflow.
	before := DateAndTime now.
	first := workflow createVersion.
	self assert: (workflow currentVersion isIdenticalTo: first).
	self deny: workflow hasUnversionedChanges.
	workflow draftChanged.
	second := workflow createVersion.
	self assert: (workflow currentVersion isIdenticalTo: second).
	self deny: workflow hasUnversionedChanges.
	self assert: first number equals: 1.
	self assert: second number equals: 2.
	self assert: first previous isNil.
	self assert: (second previous isIdenticalTo: first).
	self assert: first createdAt >= before.
	self assert: second createdAt >= first createdAt.
	{ first. second } do: [ :each |
		self assert: (each flow version isIdenticalTo: each).
		self assert: each flow workflow identicalTo: workflow ]
]

{ #category : 'tests' }
FBWorkflowTest >> testWithoutHistoryAVersionHasNoPredecessorAndTheNumberCounts [
	| workflow second |
	workflow := self workflow.
	workflow keepsVersionHistory: false.
	workflow createVersion.
	workflow draftChanged.
	second := workflow createVersion.
	self assert: second number equals: 2.
	self assert: second previous isNil.
	self assert: (workflow currentVersion isIdenticalTo: second)
]

{ #category : 'private' }
FBWorkflowTest >> transitionsOf: aFlow [
	^ aFlow nodes asArray flatCollect: [ :each | each outgoing asArray ]
]

{ #category : 'private' }
FBWorkflowTest >> waitingWorkflow [
	"a workflow whose draft is start -> wait (goes on for an odd value) -> end, without a version"

	| workflow wait |
	workflow := FBTestWorkflow new.
	wait := workflow draft start addOutgoingNode: (FBPluggableWait new condition: [ :x | x odd ]; yourself).
	wait addOutgoingNode: FBEndEvent new.
	workflow forgetReports.
	^ workflow
]

{ #category : 'private' }
FBWorkflowTest >> wiringOf: aFlow [
	^ aFlow nodes asArray collect: [ :node |
		  {
			  node id.
			  node class.
			  node name.
			  (node incoming asArray collect: [ :each | { each id. each source id. each target id } ]).
			  (node outgoing asArray collect: [ :each | { each id. each source id. each target id } ]) } ]
]

{ #category : 'private' }
FBWorkflowTest >> workflow [
	"a workflow whose draft is start -> task -> end, without a version"

	| workflow task |
	workflow := FBTestWorkflow new.
	task := workflow draft start addOutgoingNode: (FBTask named: 'task').
	task addOutgoingNode: FBEndEvent new.
	workflow forgetReports.
	^ workflow
]
