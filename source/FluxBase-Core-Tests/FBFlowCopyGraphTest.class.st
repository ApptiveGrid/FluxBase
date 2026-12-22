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
