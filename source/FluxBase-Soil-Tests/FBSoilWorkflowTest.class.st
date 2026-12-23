"
An FBWorkflow and its versions in a Soil database in which nodes, transitions and flows are clusters of their own (FluxBase-Soil). Versions, their predecessors and the references back to the workflow have to come back from the database, a new version may write nothing of the draft or of older versions again, and older versions are read only when somebody asks for them.

FBWorkflow is a cluster root as well, so that the draft and the versions refer to one record of the workflow, no matter what holds it: a key of the database root, another object or only a sub flow node of a calling flow.
"
Class {
	#name : 'FBSoilWorkflowTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilWorkflowTest >> allRecordIds [
	"the object ids of all records of the first segment"

	^ (1 to: self recordCount) collect: [ :each | SoilObjectId segment: 1 index: each ]
]

{ #category : 'private' }
FBSoilWorkflowTest >> callerOf: aWorkflow [
	"start -> call (sub flow node) -> end"

	| start call |
	start := FBStartEvent new.
	call := start addOutgoingNode: (FBSubFlowNode named: 'call').
	call subFlow: aWorkflow.
	call addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilWorkflowTest >> hasRead: anObjectId [
	"whether the current transaction has read this record. A proxy that was never sent a message does not count"

	^ (transaction objectAt: anObjectId ifAbsent: [ nil ]) isNotNil
]

{ #category : 'private' }
FBSoilWorkflowTest >> objectIdsOf: aFlow [
	"the object ids of the flow, its nodes and its transitions"

	^ (self partsOf: aFlow) collect: [ :each | transaction objectIdOf: each ]
]

{ #category : 'private' }
FBSoilWorkflowTest >> objectIdsOfVersion: aVersion [
	"the object ids of the version, first, and of its flow, nodes and transitions"

	^ (OrderedCollection with: (transaction objectIdOf: aVersion))
		  addAll: (self objectIdsOf: aVersion flow);
		  yourself
]

{ #category : 'private' }
FBSoilWorkflowTest >> partsOf: aFlow [

	^ (OrderedCollection with: aFlow)
		  addAll: aFlow nodes;
		  addAll: (aFlow nodes asArray flatCollect: [ :each | each outgoing asArray ]);
		  yourself
]

{ #category : 'private' }
FBSoilWorkflowTest >> positionsOf: someObjectIds [
	"where the current version of each record lies. A record that is written again gets a new position"

	^ someObjectIds collect: [ :each |
		  ((soil objectRepository segmentAt: each segment) locationsAt: each index upToReadVersion: nil) first ]
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testAChangeOfALoadedDraftIsReported [
	"the node, its flow and the draft of the workflow all come back as proxies"

	| workflow task |
	workflow := self workflow.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	workflow forgetReports.
	task := self nodeNamed: 'task' in: workflow currentVersion flow.
	task propertyAt: #note put: 1.
	self assert: workflow resetNodes isEmpty.
	self deny: workflow hasUnversionedChanges.

	task := self nodeNamed: 'task' in: workflow draft.
	task propertyAt: #note put: 1.
	self assert: workflow resetNodes size equals: 1.
	task outgoing first condition: [ :x | true ].
	self assert: workflow resetNodes size equals: 2.
	self assert: workflow discardCount equals: 0.
	task addOutgoingNode: (FBTask named: 'added').
	self assert: workflow discardCount > 0.
	self commitAndReload.

	self assert: (self fetch: #workflow) hasUnversionedChanges
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testALoadedVersionHasTheClassOfTheDraft [

	| workflow version instance |
	workflow := self workflow.
	[
	FBTestFlow activationClass: FBTestActivation.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	version := (self fetch: #workflow) currentVersion.
	self assert: version isSoilProxy.
	self assert: version flow isSoilProxy.
	self assert: (version flow isMemberOf: FBTestFlow).
	instance := version flow newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	self assert: instance activations isNotEmpty.
	self assert: (instance activations allSatisfy: [ :each | each class == FBTestActivation ]) ]
		ensure: [ FBTestFlow activationClass: nil ]
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testASubFlowCallOfALoadedWorkflowRunsItsCurrentVersion [
	"the calling flow is stored before the second version is made, so what the node holds has to be the workflow itself and not a state of it"

	| workflow instance child |
	workflow := self workflow.
	workflow createVersion.
	self store: workflow at: #workflow.
	self store: (self callerOf: workflow) at: #caller.
	self commitAndReload.

	workflow := self fetch: #workflow.
	workflow draftChanged.
	workflow createVersion.
	self commitAndReload.

	instance := (self fetch: #caller) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	workflow := self fetch: #workflow.
	child := instance subFlowInstances first flow.
	self assert: child version number equals: 2.
	self assert: (child isIdenticalTo: workflow currentVersion flow).
	self assert: ((self nodeNamed: 'call' in: (self fetch: #caller)) subFlow isIdenticalTo: workflow)
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testASubFlowNodeHoldingAWorkflowAloneRunsItsNewVersion [
	"nothing but the node of the calling flow holds the workflow. The new version is made on what the draft names as its workflow, which has to be the one the node calls"

	| workflow instance child |
	workflow := self workflow.
	workflow createVersion.
	self store: (self callerOf: workflow) at: #caller.
	self commitAndReload.

	workflow := (self nodeNamed: 'call' in: (self fetch: #caller)) subFlow.
	workflow draft workflow draftChanged.
	workflow draft workflow createVersion.
	self commitAndReload.

	instance := (self fetch: #caller) newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	child := instance subFlowInstances first flow.
	workflow := (self nodeNamed: 'call' in: (self fetch: #caller)) subFlow.
	self assert: child version number equals: 2.
	self assert: (child isIdenticalTo: workflow currentVersion flow).
	self assert: (workflow draft workflow isIdenticalTo: workflow)
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testAVersionSharesNoNodeOrTransitionWithTheDraftAfterReload [

	| workflow draftIds firstIds secondIds |
	workflow := self workflow.
	workflow createVersion.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	draftIds := self objectIdsOf: workflow draft.
	firstIds := self objectIdsOf: workflow currentVersion previous flow.
	secondIds := self objectIdsOf: workflow currentVersion flow.
	self assert: (draftIds , firstIds , secondIds) asSet size equals: draftIds size * 3.
	self assert: (self wiringOf: workflow currentVersion flow) equals: (self wiringOf: workflow draft).
	self assert: (self wiringOf: workflow currentVersion previous flow) equals: (self wiringOf: workflow draft).
	workflow currentVersion flow nodes do: [ :each |
		self assert: (each flow isIdenticalTo: workflow currentVersion flow).
		self deny: (each isIdenticalTo: (workflow draft nodeWithId: each id)) ]
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testAnInstanceStaysOnItsVersionAfterReload [

	| workflow instance first newer |
	workflow := self waitingWorkflow.
	workflow createVersion.
	instance := workflow newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #waiting.
	self store: workflow at: #workflow.
	self store: instance at: #instance.
	self commitAndReload.

	workflow := self fetch: #workflow.
	(self nodeNamed: 'task' in: workflow draft) name: 'renamed'.
	workflow draftChanged.
	workflow createVersion.
	self commitAndReload.

	workflow := self fetch: #workflow.
	instance := self fetch: #instance.
	self assertTheGraphIsSharedBy: instance.
	first := workflow currentVersion previous.
	self assert: first number equals: 1.
	self assert: (instance flow isIdenticalTo: first flow).
	self assert: instance flow version number equals: 1.
	instance resumeWaitingAt: instance suspended first with: 7.
	instance execute.
	self assert: instance state equals: #done.
	self assert: (instance activations anySatisfy: [ :each | each node name = 'task' ]).
	self assert: (instance activations allSatisfy: [ :each | each node flow isIdenticalTo: first flow ]).

	newer := workflow newInstance.
	self assert: (newer flow isIdenticalTo: workflow currentVersion flow).
	self assert: newer flow version number equals: 2.
	newer executeWith: 1.
	newer resumeWaitingAt: newer suspended first with: 7.
	newer execute.
	self assert: newer state equals: #done.
	self assert: (newer activations anySatisfy: [ :each | each node name = 'renamed' ])
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testBackReferencesReachAWorkflowThatAnotherObjectHolds [
	"a workflow held by another object, here an array, has a record of its own: after loading, the draft and the versions name the very workflow the holder has"

	| workflow |
	workflow := self workflow.
	workflow createVersion.
	self store: (Array with: workflow) at: #holder.
	self commitAndReload.

	workflow := (self fetch: #holder) first.
	self assert: (workflow currentVersion flow workflow isIdenticalTo: workflow).
	self assert: (workflow currentVersion flow version isIdenticalTo: workflow currentVersion).
	self assert: (workflow draft workflow isIdenticalTo: workflow)
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testCreateVersionWritesNewRecordsAndTheWorkflowOnly [
	"the second round has an older version in the database besides the current one"

	| workflow ids positions changed workflowId |
	workflow := self workflow.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	2 timesRepeat: [
		workflow := self fetch: #workflow.
		ids := self allRecordIds.
		positions := self positionsOf: ids.
		workflowId := transaction objectIdOf: workflow.
		workflow createVersion.
		self commitAndReload.

		"the flow of the new version, its nodes and transitions, and the version itself"
		self assert: self recordCount - ids size equals: (self partsOf: (self fetch: #workflow) draft) size + 1.
		changed := (1 to: ids size)
			           reject: [ :index | (positions at: index) = (self positionsOf: { (ids at: index) }) first ]
			           thenCollect: [ :index | ids at: index ].
		self assert: changed asArray equals: { workflowId } ]
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testDiscardingTheDraftSurvivesReload [

	| workflow draftId task |
	workflow := self workflow.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	self deny: workflow hasUnversionedChanges.
	draftId := transaction objectIdOf: workflow draft.
	task := self nodeNamed: 'task' in: workflow draft.
	task name: 'changed'.
	task addOutgoingNode: (FBTask named: 'added').
	self commitAndReload.

	workflow := self fetch: #workflow.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow draft nodes size equals: 4.
	workflow forgetReports.
	workflow discardDraft.
	self commitAndReload.

	workflow := self fetch: #workflow.
	self deny: workflow hasUnversionedChanges.
	self assert: (transaction objectIdOf: workflow draft) equals: draftId.
	self assert: (workflow draft workflow isIdenticalTo: workflow).
	self assert: (self wiringOf: workflow draft) equals: (self wiringOf: workflow currentVersion flow).
	self assert: ((self objectIdsOf: workflow draft) asSet intersection: (self objectIdsOf: workflow currentVersion flow)) isEmpty.
	self assert: (workflow draft nodes allSatisfy: [ :each | each flow isIdenticalTo: workflow draft ]).
	self assert: workflow discardCount equals: 1
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testEveryVersionHasARecordOfItsOwn [
	"and so loading the workflow does not load its history"

	| workflow current previous |
	workflow := self workflow.
	workflow createVersion.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	current := (self fetch: #workflow) currentVersion.
	self assert: current isSoilProxy.
	previous := current previous.
	self assert: previous isSoilProxy.
	self deny: (self hasRead: (transaction objectIdOf: previous))
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testOlderVersionsAreNotReadWhenTheWorkflowIsUsed [

	| workflow firstIds secondIds instance previous |
	workflow := self workflow.
	workflow createVersion.
	workflow createVersion.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.
	workflow := self fetch: #workflow.
	firstIds := self objectIdsOfVersion: workflow currentVersion previous previous.
	secondIds := self objectIdsOfVersion: workflow currentVersion previous.
	self commitAndReload.

	workflow := self fetch: #workflow.
	instance := workflow newTestInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	instance := workflow newInstance.
	instance executeWith: 1.
	self assert: instance state equals: #done.
	self assert: (self hasRead: (transaction objectIdOf: workflow currentVersion)).
	previous := workflow currentVersion previous.
	self assert: previous isSoilProxy.
	self assert: (firstIds , secondIds noneSatisfy: [ :each | self hasRead: each ]).

	"asking the predecessor for something reads it, and only it"
	self assert: previous number equals: 2.
	self assert: (self hasRead: secondIds first).
	self assert: (secondIds allButFirst noneSatisfy: [ :each | self hasRead: each ]).
	self assert: (firstIds noneSatisfy: [ :each | self hasRead: each ])
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testOnDemandTheVersionMadeByNewInstanceSurvivesReload [

	| workflow instance current |
	workflow := self workflow.
	workflow createsVersionOnDemand: true.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	(self nodeNamed: 'task' in: workflow draft) name: 'changed'.
	workflow draftChanged.
	instance := workflow newInstance.
	self store: instance at: #instance.
	self commitAndReload.

	workflow := self fetch: #workflow.
	instance := self fetch: #instance.
	current := workflow currentVersion.
	self deny: workflow hasUnversionedChanges.
	self assert: current number equals: 2.
	self assert: current previous number equals: 1.
	self assert: (instance flow isIdenticalTo: current flow).
	self assert: (current flow nodes anySatisfy: [ :each | each name = 'changed' ]).
	self assert: (current previous flow nodes anySatisfy: [ :each | each name = 'task' ])
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testReadingAWorkflowStoredWithoutItsStateWritesNothing [
	"an object of a subclass stored before it became one comes back with nil in the instance variables it did not have and is not initialized"

	| workflow ids positions |
	workflow := FBWorkflow basicNew.
	workflow draft: FBFlow simpleFlow.
	self store: workflow at: #workflow.
	self commitAndReload.

	ids := self allRecordIds.
	positions := self positionsOf: ids.
	workflow := self fetch: #workflow.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow currentVersion isNil.
	self assert: workflow draft nodes size equals: 3.
	self assert: (workflow draft workflow isIdenticalTo: workflow).
	self assert: (workflow theNonSoilProxy instVarNamed: #currentVersion) isNil.
	self assert: (workflow theNonSoilProxy instVarNamed: #hasUnversionedChanges) isNil.
	self commitAndReload.

	self assert: self recordCount equals: ids size.
	self assert: (self positionsOf: ids) equals: positions
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testVersionsAndTheirReferencesSurviveReload [

	| workflow created first second third |
	workflow := self workflow.
	created := (1 to: 3) collect: [ :each |
		           workflow draftChanged.
		           workflow createVersion createdAt ].
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	third := workflow currentVersion.
	self assert: third isSoilProxy.
	second := third previous.
	first := second previous.
	self assert: first previous isNil.
	self assert: { first number. second number. third number } equals: #( 1 2 3 ).
	self assert: { first createdAt. second createdAt. third createdAt } equals: created asArray.
	{ first. second. third } do: [ :each |
		self assert: (each isMemberOf: FBFlowVersion).
		self assert: (each flow version isIdenticalTo: each).
		self assert: (each flow workflow isIdenticalTo: workflow) ].
	self assert: (workflow draft workflow isIdenticalTo: workflow)
]

{ #category : 'tests' }
FBSoilWorkflowTest >> testWithoutHistoryTheFormerVersionIsNotReachableAfterReload [

	| workflow current |
	workflow := self workflow.
	workflow keepsVersionHistory: false.
	workflow createVersion.
	self store: workflow at: #workflow.
	self commitAndReload.

	workflow := self fetch: #workflow.
	workflow draftChanged.
	workflow createVersion.
	self commitAndReload.

	current := (self fetch: #workflow) currentVersion.
	self assert: current number equals: 2.
	self assert: current previous isNil
]

{ #category : 'private' }
FBSoilWorkflowTest >> waitingWorkflow [
	"a workflow whose draft is start -> wait -> task -> end, without a version"

	| workflow wait |
	workflow := FBTestWorkflow new.
	wait := workflow draft start addOutgoingNode: (FBSoilTestWait named: 'wait').
	(wait addOutgoingNode: (FBTask named: 'task')) addOutgoingNode: FBEndEvent new.
	^ workflow
]

{ #category : 'private' }
FBSoilWorkflowTest >> wiringOf: aFlow [

	^ aFlow nodes asArray collect: [ :node |
		  {
			  node id.
			  node name.
			  (node incoming asArray collect: [ :each | { each id. each source id. each target id } ]).
			  (node outgoing asArray collect: [ :each | { each id. each source id. each target id } ]) } ]
]

{ #category : 'private' }
FBSoilWorkflowTest >> workflow [
	"a workflow whose draft is start -> task -> end, without a version"

	| workflow |
	workflow := FBTestWorkflow new.
	(workflow draft start addOutgoingNode: (FBTask named: 'task')) addOutgoingNode: FBEndEvent new.
	^ workflow
]
