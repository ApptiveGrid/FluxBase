"
Tests that the draft of an FBWorkflow reports its changes itself: one test per method of the model that changes a graph, each for the draft, for the flow of a version and for a flow without a workflow.
"
Class {
	#name : 'FBDraftReportingTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'asserting' }
FBDraftReportingTest >> assertNothingReportedTo: aWorkflow [
	self assert: aWorkflow discardCount equals: 0.
	self assert: aWorkflow resetNodes isEmpty.
	self deny: aWorkflow hasUnversionedChanges
]

{ #category : 'asserting' }
FBDraftReportingTest >> assertSettingChange: aBlock [
	"aBlock changes a setting of one node of the flow it is given and answers that node"

	| workflow node |
	workflow := self versionedWorkflow.
	node := aBlock value: workflow draft.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow discardCount equals: 0.
	self assert: workflow resetNodes size equals: 1.
	self assert: (workflow resetNodes first isIdenticalTo: node).
	self assert: workflow createVersion number equals: 2.
	self deny: workflow hasUnversionedChanges.
	self assertSilent: aBlock
]

{ #category : 'asserting' }
FBDraftReportingTest >> assertSilent: aBlock [
	"the same change of the flow of a version and of a flow without a workflow reports nothing"

	| workflow |
	workflow := self versionedWorkflow.
	aBlock value: workflow currentVersion flow.
	self assertNothingReportedTo: workflow.
	aBlock value: (self fill: FBTestFlow new)
]

{ #category : 'asserting' }
FBDraftReportingTest >> assertStructureChange: aBlock [
	"aBlock changes the structure of the flow it is given"

	| workflow |
	workflow := self versionedWorkflow.
	aBlock value: workflow draft.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow discardCount > 0.
	self assert: workflow resetNodes isEmpty.
	self assert: workflow createVersion number equals: 2.
	self deny: workflow hasUnversionedChanges.
	self assertSilent: aBlock
]

{ #category : 'private' }
FBDraftReportingTest >> fill: aFlow [
	"start -> task -> wait -> remote -> call -> end, and a node 'lone' that nothing is connected to"

	| call |
	call := FBSubFlowNode named: 'call'.
	call subFlow: FBFlow simpleFlow.
	aFlow start addOutgoingNode: (FBPluggableTask named: 'task').
	(aFlow nodeWithName: 'task')
		--> (FBPluggableWait named: 'wait')
		--> (FBRemoteFlowTask named: 'remote')
		--> call
		--> FBEndEvent new.
	aFlow addNode: (FBTask named: 'lone').
	^ aFlow
]

{ #category : 'tests' }
FBDraftReportingTest >> testAFlowThatIsNoLongerTheDraftReportsNothing [
	| workflow former |
	workflow := self versionedWorkflow.
	former := workflow draft.
	workflow draft: FBTestFlow new.
	workflow forgetReports.
	(former nodeWithName: 'task') name: 'renamed'.
	former addNode: FBTask new.
	self assertNothingReportedTo: workflow
]

{ #category : 'tests' }
FBDraftReportingTest >> testANodeThatIsNotInAFlowReportsNothing [
	| workflow |
	workflow := self versionedWorkflow.
	(FBTask named: 'free') propertyAt: #note put: 1; --> (FBTask named: 'other').
	self assertNothingReportedTo: workflow
]

{ #category : 'tests' }
FBDraftReportingTest >> testATransitionThatIsNotConnectedReportsNothing [
	| workflow task |
	workflow := self versionedWorkflow.
	task := workflow draft nodeWithName: 'task'.
	(task when: [ :x | true ]) resultName: #other.
	(FBTransition source: task target: (workflow draft nodeWithName: 'lone')) condition: [ :x | true ].
	self assertNothingReportedTo: workflow
]

{ #category : 'tests' }
FBDraftReportingTest >> testAVersionAttachesADraftThatDoesNotKnowItsWorkflow [
	| workflow |
	workflow := self unversionedWorkflow.
	workflow draft workflow: nil.
	workflow createVersion.
	self assert: workflow draft workflow identicalTo: workflow.
	(workflow draft nodeWithName: 'task') name: 'renamed'.
	self assert: workflow hasUnversionedChanges
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddIncomingIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'lone') addIncoming: (FBTransition source: (flow nodeWithName: 'task') target: (flow nodeWithName: 'lone')) ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddIncomingNodeIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'lone') addIncomingNode: (flow nodeWithName: 'task') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddNodeIsReported [
	self assertStructureChange: [ :flow | flow addNode: (FBTask named: 'added') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddOutgoingIsReported [
	self assertStructureChange: [ :flow | (FBTransition source: (flow nodeWithName: 'task') target: (flow nodeWithName: 'lone'))
			in: [ :transition | (flow nodeWithName: 'task') addOutgoing: transition ] ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddOutgoingNodeIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') addOutgoingNode: (FBTask named: 'added') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAddingATransitionToANodeIsReported [
	self assertStructureChange: [ :flow | ((flow nodeWithName: 'lone') resultTransition: #other) addTo: (flow nodeWithName: 'task') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAssociatingNodesIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') --> (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testAttachingATransitionIsReported [
	self assertStructureChange: [ :flow | (FBTransition source: (flow nodeWithName: 'task') target: (flow nodeWithName: 'lone')) attach ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testBasicRemoveNodeIsReported [
	self assertStructureChange: [ :flow | flow basicRemoveNode: (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testBeforeTheFirstVersionAChangeDoesNotWriteTheFlag [
	| workflow |
	workflow := self unversionedWorkflow.
	(workflow draft nodeWithName: 'task') name: 'renamed'.
	self assert: (workflow instVarNamed: #hasUnversionedChanges) isNil.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow resetNodes size equals: 1
]

{ #category : 'tests' }
FBDraftReportingTest >> testConvertNodeIsReported [
	self assertStructureChange: [ :flow | flow convertNode: (flow nodeWithName: 'lone') toClass: FBPluggableTask ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testCopyingAGraphIntoADraftIsReported [
	| workflow |
	workflow := FBTestWorkflow new.
	FBFlow simpleFlow copyGraphInto: workflow draft.
	self assert: workflow discardCount > 0
]

{ #category : 'tests' }
FBDraftReportingTest >> testCopyingTheGraphOfTheDraftReportsNothing [
	| workflow |
	workflow := self versionedWorkflow.
	workflow draft copyGraph.
	self assertNothingReportedTo: workflow
]

{ #category : 'tests' }
FBDraftReportingTest >> testDetachingANodeIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') detach ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testDetachingATransitionIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') outgoing first detach ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testDiscardingTheDraftDiscardsTheTestInstanceOnce [
	| workflow |
	workflow := self versionedWorkflow.
	(workflow draft nodeWithName: 'task') name: 'renamed'.
	workflow forgetReports.
	workflow discardDraft.
	self assert: workflow discardCount equals: 1.
	self assert: workflow resetNodes isEmpty.
	self assert: workflow draft workflow identicalTo: workflow.
	self deny: workflow hasUnversionedChanges
]

{ #category : 'tests' }
FBDraftReportingTest >> testMovingTheSourceOfATransitionIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') outgoing first source: (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testReadingTheStartNodeOfADraftReportsNothing [
	| workflow start |
	workflow := FBTestWorkflow new.
	start := workflow draft start.
	self assert: (start flow isIdenticalTo: workflow draft).
	self assert: (workflow draft nodes anySatisfy: [ :each | each isIdenticalTo: start ]).
	self assert: workflow discardCount equals: 0
]

{ #category : 'tests' }
FBDraftReportingTest >> testRemoveAllNodesIsReported [
	self assertStructureChange: [ :flow | flow removeAllNodes ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRemoveIncomingIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'wait') removeIncoming: (flow nodeWithName: 'wait') incoming first ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRemoveNodeIsReported [
	self assertStructureChange: [ :flow | flow removeNode: (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRemoveOutgoingIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') removeOutgoing: (flow nodeWithName: 'task') outgoing first ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRemovingANodeItselfIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'lone') remove ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRenamingANodeIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node name: 'renamed'.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRenamingTheFlowIsReported [
	self assertStructureChange: [ :flow | flow name: 'renamed' ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testRetargetingATransitionIsReported [
	self assertStructureChange: [ :flow | (flow nodeWithName: 'task') outgoing first target: (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingAConditionIsReportedForTheSourceNode [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node outgoing first condition: [ :x | true ].
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingAPropertyIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node propertyAt: #note put: 1.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingAResultNameIsReportedForTheSourceNode [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node outgoing first resultName: #success.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheBehaviorClassIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node behaviorClass: FBTaskBehavior.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheBlockOfATaskIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node block: [ :activation | activation value: 2 ].
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheConditionOfAWaitIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'wait'.
		node condition: [ :x | x even ].
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheDefaultBehaviorClassAgainIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node behaviorClass: nil.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheDispatchPortOfARemoteFlowIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'remote'.
		node dispatchPort: nil.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheMaximumDepthIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'call'.
		node maxDepth: 3.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheMaximumWaitOfARemoteFlowIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'remote'.
		node maxWait: 1 hour.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingThePropertiesIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node properties: FBProperties new.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheStartNodeIsReported [
	self assertStructureChange: [ :flow | flow start: (flow nodeWithName: 'lone') ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheSubFlowIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'call'.
		node subFlow: FBFlow simpleFlow.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingTheTargetOfARemoteFlowIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'remote'.
		node targetFlowName: 'other'.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testSettingWhatATaskProducesIsReported [
	self assertSettingChange: [ :flow |
		| node |
		node := flow nodeWithName: 'task'.
		node produces: 2.
		node ]
]

{ #category : 'tests' }
FBDraftReportingTest >> testTheNextInstanceRunsOnAVersionWithTheChange [
	| workflow first |
	workflow := self versionedWorkflow.
	workflow createsVersionOnDemand: true.
	first := workflow currentVersion.
	self assert: (workflow newInstance flow isIdenticalTo: first flow).
	(workflow draft nodeWithName: 'task') name: 'renamed'.
	self assert: workflow newInstance flow version number equals: 2.
	self assert: (workflow currentVersion flow nodeWithName: 'renamed') isNotNil.
	(workflow draft nodeWithName: 'renamed') addOutgoingNode: (FBTask named: 'added').
	self assert: workflow newInstance flow version number equals: 3.
	self assert: (workflow currentVersion flow nodeWithName: 'added') isNotNil
]

{ #category : 'private' }
FBDraftReportingTest >> unversionedWorkflow [
	| workflow |
	workflow := FBTestWorkflow new.
	self fill: workflow draft.
	workflow forgetReports.
	^ workflow
]

{ #category : 'private' }
FBDraftReportingTest >> versionedWorkflow [
	| workflow |
	workflow := self unversionedWorkflow.
	workflow createVersion.
	workflow forgetReports.
	^ workflow
]
