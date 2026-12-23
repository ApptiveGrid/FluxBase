"
FBFlow>>copyGraph and #copyGraphInto: make a second graph out of new node and transition objects that carry the ids of the originals. These tests check what such a copy shares with the original and what it does not: the graph (nodes, transitions, their order and how they are connected) is its own, the values of the properties are shared unless a node class says otherwise, and running an instance on one of the two does not reach the other.
"
Class {
	#name : 'FBFlowCopyGraphTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'asserting' }
FBFlowCopyGraphTest >> assert: aFlow connectsLike: anotherFlow [
	"the same nodes in the same order, and at every node the same transitions in the same order between the same nodes, all told by their ids"

	self assert: (self wiringOf: aFlow) equals: (self wiringOf: anotherFlow)
]

{ #category : 'asserting' }
FBFlowCopyGraphTest >> assertRefusesSettings: aNode on: anotherNode [
	"refused, and anotherNode and its transitions keep their settings"

	| before |
	before := self settingsOf: anotherNode.
	self should: [ anotherNode copySettingsFrom: aNode ] raise: FBSettingsMismatch.
	self assert: (self settingsOf: anotherNode) equals: before
]

{ #category : 'private' }
FBFlowCopyGraphTest >> branchingFlow [
	"start -> gateway -> (a, b, c) -> merge -> end. The branches reach the merge in another order (c, a, b) than they leave the gateway"

	| start gateway a b c merge |
	start := FBStartEvent new.
	gateway := start addOutgoingNode: (FBExclusiveGateway named: 'gateway').
	a := gateway addOutgoingNode: (FBTask named: 'a').
	b := gateway addOutgoingNode: (FBTask named: 'b').
	c := gateway addOutgoingNode: (FBTask named: 'c').
	merge := FBSimpleMerge named: 'merge'.
	c --> merge.
	a --> merge.
	b --> merge.
	merge addOutgoingNode: FBEndEvent new.
	^ FBFlow new
		  start: start;
		  name: 'branching';
		  yourself
]

{ #category : 'private' }
FBFlowCopyGraphTest >> flowWithAWaitAndAJoin [
	"start -> wait (goes on for an odd value) -> split -> (a, b) -> join -> end"

	| start wait split join |
	start := FBStartEvent new.
	wait := start addOutgoingNode: (FBPluggableWait new condition: [ :x | x odd ]; yourself).
	split := wait addOutgoingNode: (FBAndSplit named: 'split').
	join := FBAndJoin named: 'join'.
	split --> (FBTask named: 'a') --> join.
	split --> (FBTask named: 'b') --> join.
	join addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBFlowCopyGraphTest >> settingsFlow [
	"start -> task -> wait -> remote -> call -> end"

	| start call |
	start := FBStartEvent new.
	call := FBSubFlowNode named: 'call'.
	call subFlow: FBFlow simpleFlow.
	start addOutgoingNode: (FBPluggableTask named: 'task').
	(start outgoing first target)
		--> (FBPluggableWait named: 'wait')
		--> (FBRemoteFlowTask named: 'remote')
		--> call
		--> FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBFlowCopyGraphTest >> settingsOf: aNode [
	"what aNode and its transitions hold, to see that nothing of it changed"

	^ { aNode name. aNode behaviorClass. aNode properties. (aNode propertyAt: #note) }
	  , (aNode outgoing asArray flatCollect: [ :each | { each condition. each resultName } ])
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testACycleIsCopied [

	| flow copy |
	flow := FBFlow withCycleForce.
	copy := flow copyGraph.
	self assert: copy connectsLike: flow
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testAnInstanceOfTheCopyRunsWhileOneOfTheOriginalWaits [

	| flow copy waiting running |
	flow := self flowWithAWaitAndAJoin.
	waiting := flow newInstance.
	waiting executeWith: 2.
	self assert: waiting state equals: #waiting.
	copy := flow copyGraph.
	running := copy newInstance.
	running executeWith: 1.
	self assert: running state equals: #done.
	self assert: waiting state equals: #waiting.
	self assert: (running activations asArray collect: [ :each | each node ]) asSet size equals: flow nodes size.
	running activations do: [ :activation |
		self assert: (copy nodes anySatisfy: [ :each | each == activation node ]).
		self deny: (flow nodes anySatisfy: [ :each | each == activation node ]) ].
	waiting activations do: [ :activation |
		self assert: (flow nodes anySatisfy: [ :each | each == activation node ]) ]
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testBehaviorClassAndSubclassStateAreCarried [

	| start call task child flow copy |
	child := FBFlow simpleFlow.
	start := FBStartEvent new.
	call := start addOutgoingNode: (FBSubFlowNode named: 'call').
	call subFlow: child.
	call maxDepth: 3.
	task := call addOutgoingNode: (FBTask named: 'task').
	task behaviorClass: FBTestTaskBehavior.
	flow := FBFlow new start: start.
	copy := flow copyGraph.
	self assert: (copy nodeWithId: call id) subFlow == child.
	self assert: (copy nodeWithId: call id) maxDepth equals: 3.
	self assert: (copy nodeWithId: task id) behaviorClass equals: FBTestTaskBehavior.
	self assert: (copy nodeWithId: task id) name equals: 'task'
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testConditionAndResultNameAreCarried [

	| flow copy condition gateway transition |
	condition := [ :x | x > 1 ].
	flow := self branchingFlow.
	gateway := flow nodeWithName: 'gateway'.
	transition := gateway outgoing first.
	transition
		condition: condition;
		resultName: #first.
	copy := flow copyGraph.
	self assert: (copy transitionWithId: transition id) condition == condition.
	self assert: (copy transitionWithId: transition id) resultName equals: #first
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testCopiedSettingsAreAsDeepAsThoseOfAGraphCopy [
	| start flow task copied owned resource |
	owned := OrderedCollection with: 1.
	resource := OrderedCollection with: 2.
	task := FBTestValueCopyingTask named: 'task'.
	start := FBStartEvent new.
	start addOutgoingNode: task.
	flow := FBFlow new start: start.
	copied := flow copyGraph nodeWithId: task id.
	task propertyAt: #owned put: owned.
	task propertyAt: #resource put: resource.
	copied copySettingsFrom: task.
	self deny: copied properties == task properties.
	self deny: (copied propertyAt: #owned) == owned.
	self assert: (copied propertyAt: #owned) equals: owned.
	self assert: (copied propertyAt: #resource) == resource.
	copied propertyAt: #later put: 1.
	self assert: (task propertyAt: #later) isNil
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testCopyingIntoAFlowOfAnotherClass [

	| flow target copy |
	flow := self branchingFlow.
	target := FBTestFlow new.
	copy := flow copyGraphInto: target.
	self assert: copy == target.
	self assert: copy connectsLike: flow.
	self assert: copy name equals: 'branching'.
	self assert: (copy nodes allSatisfy: [ :each | each flow == target ]).
	self assert: copy copyGraph class equals: FBTestFlow
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testCopyingIntoAFlowWithNodesSignals [

	| flow target nodes |
	flow := self branchingFlow.
	target := FBFlow simpleFlow.
	nodes := target nodes asArray.
	self should: [ flow copyGraphInto: target ] raise: FBFlowNotEmpty.
	self should: [ flow copyGraphInto: flow ] raise: FBFlowNotEmpty.
	self assert: target nodes asArray equals: nodes
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testCopyingSettingsIntoADraftIsReportedAsOneSettingChange [
	| workflow node source |
	workflow := FBTestWorkflow new.
	FBFlow simpleFlow copyGraphInto: workflow draft.
	workflow createVersion.
	workflow forgetReports.
	node := workflow draft start.
	source := workflow currentVersion flow nodeWithId: node id.
	node copySettingsFrom: source.
	self assert: workflow hasUnversionedChanges.
	self assert: workflow discardCount equals: 0.
	self assert: workflow resetNodes size equals: 1.
	self assert: workflow resetNodes first == node.
	workflow createVersion.
	workflow forgetReports.
	node outgoing first copySettingsFrom: source outgoing first.
	self assert: workflow resetNodes size equals: 1
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testCopyingSettingsKeepsStructureAndIds [
	| flow copy gateway source nodes transitions |
	flow := self branchingFlow.
	copy := flow copyGraph.
	gateway := copy nodeWithName: 'gateway'.
	source := flow nodeWithName: 'gateway'.
	source name: 'renamed'.
	source outgoing first condition: [ :x | true ].
	nodes := copy nodes asArray.
	transitions := (self transitionsOf: copy) asArray.
	gateway copySettingsFrom: source.
	self assert: copy connectsLike: flow.
	self assert: gateway flow == copy.
	copy nodes asArray with: nodes do: [ :now :then | self assert: now == then ].
	(self transitionsOf: copy) asArray with: transitions do: [ :now :then | self assert: now == then ].
	self assert: (gateway outgoing allSatisfy: [ :each | each source == gateway ]).
	self assert: gateway name equals: 'renamed'.
	self assert: gateway outgoing first condition == source outgoing first condition
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testEveryNodeAndTransitionIsNewAndKeepsItsId [

	| flow copy originals |
	flow := self branchingFlow.
	copy := flow copyGraph.
	originals := flow nodes asArray , (self transitionsOf: flow) asArray.
	self assert: copy nodes size equals: flow nodes size.
	self assert: (self transitionsOf: copy) size equals: (self transitionsOf: flow) size.
	copy nodes , (self transitionsOf: copy) do: [ :each |
		self deny: (originals anySatisfy: [ :original | original == each ]) ].
	self assert: copy nodes first flow == copy.
	self assert: (copy nodes allSatisfy: [ :each | each flow == copy ]).
	copy nodes do: [ :each |
		each outgoing do: [ :transition |
			self assert: transition source == each.
			self assert: transition target == (copy nodeWithId: transition target id).
			self assert: (transition target incoming anySatisfy: [ :in | in == transition ]) ] ]
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testEverySettingOfANodeArrives [
	| flow copy task copied properties |
	flow := self settingsFlow.
	copy := flow copyGraph.
	task := flow nodeWithName: 'task'.
	copied := copy nodeWithId: task id.
	task name: 'renamed'.
	task behaviorClass: FBTestTaskBehavior.
	properties := FBProperties new.
	task properties: properties.
	task propertyAt: #note put: 'new'.
	copied copySettingsFrom: task.
	self assert: copied name equals: 'renamed'.
	self assert: copied behaviorClass equals: FBTestTaskBehavior.
	self assert: (copied propertyAt: #note) equals: 'new'.
	task behaviorClass: nil.
	task properties: nil.
	copied copySettingsFrom: task.
	self assert: copied behaviorClass equals: task defaultBehaviorClass.
	self assert: copied properties isNil
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testEverySettingOfASubclassArrives [
	| flow copy take block condition port child |
	flow := self settingsFlow.
	copy := flow copyGraph.
	take := [ :name | (copy nodeWithName: name) copySettingsFrom: (flow nodeWithName: name) ].
	block := [ :activation | activation value: 2 ].
	condition := [ :x | x even ].
	port := FBPluggableDispatchPort new.
	child := FBFlow simpleFlow.
	(flow nodeWithName: 'task') block: block.
	(flow nodeWithName: 'wait') condition: condition.
	(flow nodeWithName: 'remote')
		targetFlowName: 'other';
		maxWait: 1 hour;
		dispatchPort: port.
	(flow nodeWithName: 'call')
		maxDepth: 3;
		subFlow: child.
	#( 'task' 'wait' 'remote' 'call' ) do: take.
	self assert: (copy nodeWithName: 'task') block == block.
	self assert: ((copy nodeWithName: 'wait') instVarNamed: #condition) == condition.
	self assert: (copy nodeWithName: 'remote') targetFlowName equals: 'other'.
	self assert: (copy nodeWithName: 'remote') maxWait equals: 1 hour.
	self assert: (copy nodeWithName: 'remote') dispatchPort == port.
	self assert: (copy nodeWithName: 'call') maxDepth equals: 3.
	self assert: (copy nodeWithName: 'call') subFlow == child.
	(flow nodeWithName: 'task') produces: 5.
	take value: 'task'.
	self assert: (copy nodeWithName: 'task') block == (flow nodeWithName: 'task') block
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testEverySettingOfATransitionArrives [
	| flow copy transition copied condition source target |
	flow := self branchingFlow.
	copy := flow copyGraph.
	transition := (flow nodeWithName: 'gateway') outgoing first.
	copied := copy transitionWithId: transition id.
	source := copied source.
	target := copied target.
	condition := [ :x | x > 1 ].
	transition
		condition: condition;
		resultName: #first.
	copied copySettingsFrom: transition.
	self assert: copied condition == condition.
	self assert: copied resultName equals: #first.
	self assert: copied source == source.
	self assert: copied target == target.
	self assert: copied id equals: transition id
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testOrderOfNodesAndTransitionsIsKept [

	| flow copy gateway merge |
	flow := self branchingFlow.
	copy := flow copyGraph.
	self assert: copy connectsLike: flow.
	gateway := copy nodeWithName: 'gateway'.
	merge := copy nodeWithName: 'merge'.
	self assert: (gateway outgoing asArray collect: [ :each | each target name ]) equals: #( 'a' 'b' 'c' ).
	self assert: (merge incoming asArray collect: [ :each | each source name ]) equals: #( 'c' 'a' 'b' )
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testPropertiesAreTheCopysOwn [

	| flow copy original copied value |
	flow := self branchingFlow.
	original := flow nodeWithName: 'a'.
	value := OrderedCollection with: 1.
	original propertyAt: #shared put: value.
	original propertyAt: #changed put: 'before'.
	original propertyAt: #removed put: 'kept'.
	copy := flow copyGraph.
	copied := copy nodeWithName: 'a'.
	self deny: copied properties == original properties.
	self assert: (copied propertyAt: #shared) == value.
	copied propertyAt: #changed put: 'on the copy'.
	copied propertyAt: #added put: 'on the copy'.
	(copied properties instVarNamed: #dictionary) removeKey: #removed.
	self assert: (original propertyAt: #changed) equals: 'before'.
	self assert: (original propertyAt: #added) isNil.
	self assert: (original propertyAt: #removed) equals: 'kept'.
	original propertyAt: #changed put: 'on the original'.
	original propertyAt: #late put: 'on the original'.
	(original properties instVarNamed: #dictionary) removeKey: #shared.
	self assert: (copied propertyAt: #changed) equals: 'on the copy'.
	self assert: (copied propertyAt: #late) isNil.
	self assert: (copied propertyAt: #shared) == value
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testRemovingAnotherNodeLeavesTheStart [

	| flow start |
	flow := self branchingFlow.
	start := flow start.
	flow removeNode: (flow nodeWithName: 'a').
	(flow nodeWithName: 'b') remove.
	self assert: (flow instVarNamed: #start) == start
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testRemovingTheStartNodeLeavesNoStart [
	"by either way of removing a node, and handed the node itself or a stand-in for it"

	{
		[ :flow :start | flow removeNode: start ].
		[ :flow :start | start remove ].
		[ :flow :start | flow removeNode: (FBTestForwardingProxy on: start) ].
		[ :flow :start | flow removeNode: (FBTestIdentityProxy on: start) ] } do: [ :remove |
		| flow start copy newStart |
		flow := self branchingFlow.
		start := flow start.
		remove value: flow value: start.
		self assert: (flow instVarNamed: #start) isNil.
		copy := flow copyGraph.
		self assert: copy connectsLike: flow.
		self assert: copy nodes size equals: flow nodes size.
		self assert: (copy instVarNamed: #start) isNil.
		newStart := flow start.
		self deny: newStart == start.
		self assert: (flow nodeWithId: newStart id) == newStart ]
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testSettingsAreTakenFromAProxy [
	| flow copy gateway copied |
	flow := self branchingFlow.
	copy := flow copyGraph.
	gateway := flow nodeWithName: 'gateway'.
	copied := copy nodeWithId: gateway id.
	gateway name: 'renamed'.
	gateway outgoing first resultName: #first.
	copied copySettingsFrom: (FBTestIdentityProxy on: gateway).
	self assert: copied name equals: 'renamed'.
	self assert: copied outgoing first resultName equals: #first
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testSettingsOfANodeWithOtherTransitionsAreRefused [
	| flow gateway more fewer replaced |
	flow := self branchingFlow.
	gateway := flow copyGraph nodeWithName: 'gateway'.
	more := flow copyGraph nodeWithName: 'gateway'.
	more name: 'renamed'.
	more outgoing first resultName: #changed.
	more addOutgoingNode: (FBTask named: 'd').
	fewer := flow copyGraph nodeWithName: 'gateway'.
	fewer name: 'renamed'.
	fewer outgoing first resultName: #changed.
	fewer outgoing last detach.
	replaced := flow copyGraph nodeWithName: 'gateway'.
	replaced name: 'renamed'.
	replaced outgoing first resultName: #changed.
	replaced outgoing last detach.
	replaced addOutgoingNode: (FBTask named: 'd').
	{ more. fewer. replaced } do: [ :each | self assertRefusesSettings: each on: gateway ]
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testSettingsOfAnotherClassOrIdAreRefused [
	| flow copy gateway other transition |
	flow := self branchingFlow.
	copy := flow copyGraph.
	gateway := copy nodeWithName: 'gateway'.
	self assertRefusesSettings: (flow nodeWithName: 'a') on: gateway.
	self assertRefusesSettings: self branchingFlow start on: copy start.
	other := flow convertNode: (flow nodeWithName: 'gateway') toClass: FBMultiChoiceGateway.
	other name: 'renamed'.
	self assertRefusesSettings: other on: gateway.
	transition := gateway outgoing first.
	self should: [ transition copySettingsFrom: gateway outgoing second ] raise: FBSettingsMismatch.
	self assert: transition resultName isNil
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testStartAndNameAreThoseOfTheCopy [

	| flow copy |
	flow := self branchingFlow.
	copy := flow copyGraph.
	self assert: copy start == (copy nodeWithId: flow start id).
	self deny: copy start == flow start.
	self assert: copy name equals: 'branching'.
	copy := FBFlow new copyGraph.
	self assert: (copy instVarNamed: #start) isNil.
	self assert: copy nodes isEmpty.
	self assert: copy name isNil
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testTheOriginalIsUntouched [

	| flow before nodes transitions |
	flow := self branchingFlow.
	nodes := flow nodes asArray.
	transitions := (self transitionsOf: flow) asArray.
	before := nodes collect: [ :each |
		          { each flow. each incoming. each incoming asArray. each outgoing. each outgoing asArray } ].
	before := before , (transitions collect: [ :each | { each source. each target } ]).
	flow copyGraph.
	self assert: flow nodes asArray size equals: nodes size.
	flow nodes asArray with: nodes do: [ :now :then | self assert: now == then ].
	(nodes collect: [ :each |
		 { each flow. each incoming. each incoming asArray. each outgoing. each outgoing asArray } ])
	, (transitions collect: [ :each | { each source. each target } ])
		with: before
		do: [ :now :then |
			now with: then do: [ :a :b |
				(b isKindOf: Array)
					ifTrue: [
						self assert: a size equals: b size.
						a with: b do: [ :x :y | self assert: x == y ] ]
					ifFalse: [ self assert: a == b ] ] ]
]

{ #category : 'tests' }
FBFlowCopyGraphTest >> testTheValueHookDecidesWhatANodeCopies [

	| start task flow copy owned resource copied |
	owned := OrderedCollection with: 1.
	resource := OrderedCollection with: 2.
	start := FBStartEvent new.
	task := start addOutgoingNode: (FBTestValueCopyingTask named: 'task').
	task propertyAt: #owned put: owned.
	task propertyAt: #resource put: resource.
	flow := FBFlow new start: start.
	copy := flow copyGraph.
	copied := copy nodeWithId: task id.
	self deny: (copied propertyAt: #owned) == owned.
	self assert: (copied propertyAt: #owned) equals: owned.
	self assert: (copied propertyAt: #resource) == resource.
	self assert: (task propertyAt: #owned) == owned
]

{ #category : 'private' }
FBFlowCopyGraphTest >> transitionsOf: aFlow [

	^ aFlow nodes flatCollect: [ :each | each outgoing ]
]

{ #category : 'private' }
FBFlowCopyGraphTest >> wiringOf: aFlow [

	^ aFlow nodes asArray collect: [ :node |
		  {
			  node id.
			  node class.
			  (node incoming asArray collect: [ :each |
				   { each id. each source id. each target id } ]).
			  (node outgoing asArray collect: [ :each |
				   { each id. each source id. each target id } ]) } ]
]
