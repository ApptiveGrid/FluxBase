Class {
	#name : 'FBFlowInstance',
	#superclass : 'Object',
	#instVars : [
		'id',
		'flow',
		'executor',
		'announcer',
		'events',
		'activations',
		'metadata',
		'joinStates',
		'subFlowInstances',
		'scope',
		'waitingRegistry'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'as yet unclassified' }
FBFlowInstance >> aboutToTransition: aNode [
	"subclasses can overwrite this method to act before a transition
	is taken. This enables checks if a transition is possible before
	adding an activation for it"
]

{ #category : 'convenience' }
FBFlowInstance >> activate: anActivation [ 
	self addEvent: (FBNodeActivationStarted new
		activation: anActivation).
	anActivation activate.
	self addEvent: (FBNodeActivationDone new
		activation: anActivation)

]

{ #category : 'convenience' }
FBFlowInstance >> activateProtected: activation [
	"run one activation, and notice when it was the last.

	Every activation of every executor of mine passes through here - a step of the root
	executor, a parallel iteration, a resume from outside, a child node of a sub flow
	(through the child instance's own #activateProtected:) - so this is the one boundary
	at which 'the instance is over' can be asked honestly, whichever loop drives the
	steps. #atEnd is false while a scope or sub flow frame is on top, and the moments
	when nothing is pending or suspended only because a transition is half made lie
	inside FBBaseExecutor>>resume:withToken:value:, not at this boundary.

	An instance that errored has stopped rather than ended: the error event stays its
	last word and its run bookkeeping stays for inspection, see #ended"

	[ [ self activate: activation ]
		on: FBError  
		do: [ :error |
			activation errored.
			self addEvent: (FBNodeActivationErrored new 
				activation: activation;
				activationError: error messageText)  ] ]
		on: Error 
		do: [ :error | 
			activation errored.
			self addEvent: (FBNodeActivationErrored new 
				activation: activation;
				activationError: error messageText).
			error pass ].
	(self atEnd and: [ self hasErrors not ]) ifTrue: [ self ended ]
]

{ #category : 'accessing' }
FBFlowInstance >> activationClass [
	^ flow activationClass
]

{ #category : 'accessing' }
FBFlowInstance >> activeExecutors [
    "every executor that can currently hold a waiting node: this instance's own plus
    those of the flow instances executing inside it. the single traversal both
    #suspended and #resumeWaitingAt:with: work off, kept in instance order so the
    outermost instance is searched first"
    ^ self activeFlowInstances flatCollect: [ :each | each executors ]
]

{ #category : 'accessing' }
FBFlowInstance >> activeFlowInstances [
    "this instance followed by the flow instances currently executing inside it,
    outermost first. each sub flow call pushes a FBSubFlowExecutor frame onto the
    caller's executor stack, and that frame's child instance is the next link. sub
    flow calls are synchronous, so only the last instance of this chain is ever
    advancing and the chain is the path a step takes down into the nested flows.
    its length is bounded by FBSubFlowNode>>maxDepth"
    | instances current |
    instances := OrderedCollection with: self.
    current := self.
    [ current := current activeSubFlowInstance. current notNil ] whileTrue: [
        instances add: current ].
    ^ instances
]

{ #category : 'accessing' }
FBFlowInstance >> activeSubFlowInstance [
    "the sub flow instance of the frame on top of this instance's executor stack, nil
    when this instance is not currently inside a sub flow call. a sub flow pushes its
    own frames onto its own stack, so the top frame here is always the sub flow call
    this instance itself is suspended in"
    ^ (executor notNil and: [ executor isSubFlow ])
        ifTrue: [ executor childInstance ]
        ifFalse: [ nil ]
]

{ #category : 'accessing' }
FBFlowInstance >> activationOfNode: aFBNode [
	^ self activations 
		detect: [ :each | aFBNode isIdenticalTo: each node ]
		ifNone: [ Error signal: 'no activation found for node' ]
]

{ #category : 'accessing' }
FBFlowInstance >> activations [
	"an instance stored in an older form comes back from Soil without activations (nil).
	It reads as an instance that has none, so every reader can walk them. Nothing is
	written on the read"

	^ activations ifNil: [ #() ]
]

{ #category : 'events' }
FBFlowInstance >> addEvent: aFBFlowEvent [
	events ifNil: [ events := OrderedCollection new ].
	events add: (aFBFlowEvent
			 flowInstance: self;
			 yourself).
	self announce: aFBFlowEvent
]

{ #category : 'accessing' }
FBFlowInstance >> addSubFlowInstance: aFBFlowInstance [
    self subFlowInstances add: aFBFlowInstance
]

{ #category : 'accessing' }
FBFlowInstance >> allFlowInstances [
	"me and the instances of every sub flow call I made, and theirs - running or over,
	unlike #activeFlowInstances"

	^ (OrderedCollection with: self)
		  addAll: ((subFlowInstances ifNil: [ #() ]) flatCollect: [ :each | each allFlowInstances ]);
		  yourself
]

{ #category : 'announcements' }
FBFlowInstance >> announce: aFBModelEvent [
	announcer ifNil: [ announcer := Announcer new ].
	announcer announce: aFBModelEvent 
]

{ #category : 'accessing' }
FBFlowInstance >> announcer [
	^ announcer
]

{ #category : 'testing' }
FBFlowInstance >> atEnd [
	"am I over? The one definition: my root executor is back on top and has nothing
	pending and nothing suspended. While a scope or a sub flow frame lies on top I am
	not over, whatever the root's own queues look like - and once the root is on top,
	the stack is the root alone. #state answers #done off this (or #error, when a step
	failed on the way); #activateProtected: notices the moment it turns true. An
	instance without an executor has not begun and is not over - unless it was
	cancelled before it began, which #state reads off the root scope first"
	executor ifNil: [ ^ false ].
	^ self isRootExecutor and: [ executor atEnd ]
]

{ #category : 'finalization' }
FBFlowInstance >> buildRootExecutor [
	^ FBFlowExecutor new 
			flowInstance: self;
			scheduleStart 
]

{ #category : 'executing' }
FBFlowInstance >> descendFrom: aToken [
	"my first strand descends from aToken - the token of the activation that calls me as a
	sub flow. #scheduleStart queued my start under a token of my root scope; the one put
	here instead carries that scope too, and #parent besides, and FBFlowExecutor>>step
	hands it to the start activation the way it hands every other queued token on.

	#parent, not #splitId: a sub flow is a call, not a branch of the caller's split.
	Sequence, not nesting - the same relation FBBaseActivation>>childToken records. The
	nesting is the scope's, set before this is sent (FBSubFlowBehavior>>execute).

	This is what lets an address handed out in the calling instance reach a wait in me:
	FBWaitingReservation resolves by token ancestry, and without this link no token of mine
	descended from anything outside. It is also the one reference from a child back up -
	through the token, not the instance - and FBBaseActivation>>waitForNode:withToken:
	uses it to find a reservation made upstream"

	self initializeExecutor.
	executor firstPending token: (FBToken new parent: aToken; scope: self scope; yourself)
]

{ #category : 'executing' }
FBFlowInstance >> dropWaitingEntriesMatching: aSuspension token: aToken [
	"forget the address of mine that names the wait going on: aSuspension, parked on
	aToken - the step a continuation makes as it takes the suspension out, see
	FBBaseExecutor>>resume:withToken:value:. The token tells the wait's entry apart from
	the entries of other strands parked at the same suspension - two iterations of a
	parallel scope wait at one transition or node, one entry each - which keep theirs.
	With no token to go by (nil: a suspension parked before tokens were kept) every entry
	of the suspension falls, there being nothing to tell them apart.

	Mine only, by design: an entry is registered on the instance whose executor holds the
	suspension (FBBaseActivation>>waitForNode:withToken:), and the executor resuming is
	that one. A reservation names a node ahead of its wait, not a suspension, answers
	FBWaitingAddress>>matchesSuspension: with false and stands until it resumed something
	itself. Read off #waitingRegistry, which answers a throwaway when nothing was ever
	registered here - then there is nothing to forget and nothing is created"

	(waitingRegistry ifNil: [ ^ self ]) entries
		select: [ :each |
			(each matchesSuspension: aSuspension)
				and: [ aToken isNil or: [ each token == aToken ] ] ]
		thenDo: [ :each | waitingRegistry takeEntryFor: each correlationId ]
]

{ #category : 'executing' }
FBFlowInstance >> ended [
	"the one moment 'this instance is over' - reached from #activateProtected: when the
	activation that just ran left nothing pending and nothing suspended with the root
	executor on top, and nothing errored. Recorded as an FBFlowInstanceEnded for the
	event log and for whoever observes me. An instance in #error does not get here: it
	stopped, and what it left behind is what there is to look at.

	What is bookkeeping of the run and not of the result falls here. #joinStates grows
	by one entry per pass through a split - every iteration of a loop or a parallel
	scope is its own split execution - and nothing could remove them before, since a join cannot tell on its own whether a further arrival may still
	come (the latch in FBJoinBehavior>>execute exists for exactly that). Once nothing
	runs, nothing arrives. The waiting registry falls with them: an address of mine names
	a wait, and there is none left - an entry whose wait was resumed went with the resume
	(FBBaseExecutor>>resume:withToken:value:), and a reservation for a node the flow never
	reached is dead now. After me, #waitingEntryFor: answers nil for every address I ever
	handed out, and a signal on one is as silent as on a consumed one.

	Not reached for an instance that was already over when it was persisted - no step
	happens there any more - and reached again only if something runs me again, which
	nothing does"

	self hasEnded ifTrue: [ ^ self ].
	joinStates := nil.
	waitingRegistry := nil.
	self addEvent: FBFlowInstanceEnded new
]

{ #category : 'accessing' }
FBFlowInstance >> events [
	^ events 
]

{ #category : 'accessing' }
FBFlowInstance >> eventsOfActivation: aFBActivation [ 
	^ self events select: [ :each | (each isKindOf: FBNodeActivationEvent) and: [ each activation = aFBActivation ] ]
]

{ #category : 'events' }
FBFlowInstance >> eventsOfNode: aFBNode [
	^ (self activationOfNode: aFBNode) ifNotNil: [ :activation | activation events ]
]

{ #category : 'executing' }
FBFlowInstance >> execute [ 
	self initializeExecutor.
	[  self executor hasPending ] whileTrue: [
		executor step ]

]

{ #category : 'executing' }
FBFlowInstance >> executeWith: anObject [
	self initialValue: anObject.
	self execute
]

{ #category : 'accessing' }
FBFlowInstance >> executor [ 
	^ executor 
]

{ #category : 'accessing' }
FBFlowInstance >> executors [
	"the live executor stack, outermost first - derived from #executor and the
	#suspendedExecutor chain rather than stored, which is the same set of links
	FBBaseExecutor>>rootExecutor already walks.

	it used to be an instance variable that #pushExecutor: appended to and
	#popExecutor: never removed from, so it accumulated every executor any scope had
	ever opened. that is what let #parallelExecutorFrom:ifAbsent: answer a finished
	executor from an earlier iteration of an enclosing parallel scope - see
	FBFlowTest>>testNestedParallelNodeInnerForkOutputFollowsRunningIteration.
	deriving it makes the accumulation unrepresentable instead of relying on every
	push/pop path to keep a second structure in agreement with #executor"

	| stack current |
	stack := OrderedCollection new.
	current := executor.
	[ current notNil ] whileTrue: [
		stack addFirst: current.
		current := current suspendedExecutor ].
	^ stack
]

{ #category : 'executing' }
FBFlowInstance >> failNext: aString [
	"take my next step as one whose node fails with aString, without running the node -
	for the one who drives me and lost a step to an error that was not its node's: the
	step is gone, and what is left to say is that I stopped where it was. The step goes
	the whole way a step goes whose node throws (#activateProtected:): its activation is
	errored and says aString in my events, I read #error, and a sub flow I am in ends the
	way an errored sub flow ends - behind its caller's #error transition, if one is
	modelled.

	The node is stopped in the moment it is announced as started, by the FBError a node
	signals itself when it fails, so nothing of it runs. That is why this listens rather
	than asks: a step that goes through has nothing to check on its way, and whatever
	fails it is here. The subscriptions are to the instances a step can start a node in,
	and they last for the step. A step that starts no node - a branch inside a loop
	whose condition does not hold - is taken as it is, and the next one is tried.

	Answers whether a node failed, false when nothing was left to step"

	| failed failing |
	self initializeExecutor.
	failed := false.
	failing := [ :event |
		failed ifFalse: [
			failed := true.
			FBError signal: aString ] ].
	[ failed or: [ self executor hasPending not ] ] whileFalse: [
		| subscriptions |
		subscriptions := self activeFlowInstances collect: [ :each |
			each -> (each whenAnnounced: FBNodeActivationStarted do: failing) ].
		[ self step ] ensure: [
			subscriptions do: [ :each | each key announcer removeSubscription: each value ] ] ].
	^ failed
]

{ #category : 'accessing' }
FBFlowInstance >> flow [
	^ flow
]

{ #category : 'accessing' }
FBFlowInstance >> flow: aFBFlow [ 
	flow := aFBFlow 
]

{ #category : 'testing' }
FBFlowInstance >> hasErrors [
	"whether any activation of this instance errored.

	the fact belongs here, not on the executor: FBBaseExecutor>>hasErrors answers it
	from #activations, which is this instance's one collection shared by all of its
	executors - so every executor answered identically, and #state used to loop over
	the whole stack asking the same question once per executor"

	^ self activations anySatisfy: [ :each | each hasError ]
]

{ #category : 'accessing' }
FBFlowInstance >> id [

	^ id
]

{ #category : 'accessing' }
FBFlowInstance >> id: anObject [

	id := anObject
]

{ #category : 'accessing' }
FBFlowInstance >> initialValue: anObject [
	self initializeExecutor.
	self executor initialValue: anObject
]

{ #category : 'initialization' }
FBFlowInstance >> initialize [ 
	super initialize.
	id := FBIdGenerator current newId.
	activations := OrderedCollection new
]

{ #category : 'executing' }
FBFlowInstance >> initializeExecutor [
	"the root executor, and with it the root scope: both come into being at the same
	moment, the first one that needs the instance to run - a write moment, which is what
	the scope needs (see #scope for why it must not be created on a read). The start
	token carries that scope from the first step on (FBBaseExecutor>>scheduleStart)"
	executor ifNotNil: [ ^ self ].
	self ensureScope.
	executor := self buildRootExecutor
]

{ #category : 'accessing' }
FBFlowInstance >> innermostWaitingExecutor [
    "the deepest executor of the active stack that has something suspended, or nil.

    #activeExecutors is outermost-first, so the last match is the innermost one - the
    executor that suspended most recently, which is what a caller means by 'the node
    execution just stopped on'. asking #executor directly is not the same thing: a sub
    flow call leaves an FBSubFlowExecutor current whose own #suspended is empty by
    design (see FBSubFlowExecutor>>suspended) while the wait sits in the child
    instance's executor one level in, so #executor answers nothing was suspended for
    an instance that is in fact blocked.

    use #suspended instead when the question is what blocks the instance at all rather
    than where it stopped last"

    ^ self activeExecutors reversed
          detect: [ :each | each suspended notEmpty ]
          ifNone: [ nil ]
]

{ #category : 'testing' }
FBFlowInstance >> isRootExecutor [

	^ self rootExecutor = self executor
]

{ #category : 'executing' }
FBFlowInstance >> joinStateFor: aNode split: aSplitExecution [
	"the join state of one pass through a split, in the scope that pass runs in - for
	callers outside a step. The engine goes through #joinStateFor:split:inScope:"
	^ self joinStateFor: aNode split: aSplitExecution inScope: (aSplitExecution ifNotNil: [ :each | each scope ])
]

{ #category : 'executing' }
FBFlowInstance >> joinStateFor: aNode split: aSplitExecution inScope: aScope [
	"the join state under which aNode collects the arrivals of one pass through a split,
	made on first ask and keyed by the pass (FBSplitExecution) - a loop's second pass
	through the same split gets its own. What the join waits for is what the split
	started: its #branchCount. aScope is the scope the arrival runs in, kept on the
	state so that it falls with the scope (#scopeEnded:) rather than with the whole
	instance.

	An arrival on a token persisted before splits were objects carries no split: those
	key on nil - one state per join for all of them - and expect the join's incoming
	transitions, the answer that stood before"
	joinStates ifNil: [ joinStates := Dictionary new ].
	^ joinStates
		at: { aNode. aSplitExecution }
		ifAbsentPut: [
			FBJoinState new
				joinNode: aNode;
				split: aSplitExecution;
				scope: aScope;
				expected: (aSplitExecution
					ifNil: [ aNode incoming asOrderedCollection ]
					ifNotNil: [ :each | Array new: each branchCount ]);
				yourself ]
]

{ #category : 'accessing' }
FBFlowInstance >> metadata [
	
	^ metadata ifNil: [ FBProperties new]
]

{ #category : 'accessing' }
FBFlowInstance >> metadataAt: aString [ 
	metadata ifNil: [ KeyNotFound signalFor: aString ].
	^ self metadata at: aString
]

{ #category : 'accessing' }
FBFlowInstance >> metadataAt: key ifAbsent: aBlock [
	metadata ifNil: [ ^ aBlock value ].
	^ self metadata 
		at: key 
		ifAbsent: aBlock
]

{ #category : 'accessing' }
FBFlowInstance >> metadataAt: key ifPresent: aBlock [
	metadata ifNil: [ ^ nil ].
	^ self metadata 
		at: key 
		ifPresent: aBlock
]

{ #category : 'accessing' }
FBFlowInstance >> metadataAt: key put: anObject [ 
	metadata ifNil: [ metadata := FBProperties new ].
	self metadata  
		at: key 
		put: anObject
]

{ #category : 'instance creation' }
FBFlowInstance >> newActivation [ 
	self initializeExecutor.
	^ executor newActivation 
]

{ #category : 'accessing' }
FBFlowInstance >> nextNode [
	^ self nextTransition target
]

{ #category : 'migrating' }
FBFlowInstance >> normalizePersistedQueues [
	"bring the queues of every executor of mine, and of the sub flow instances I hold,
	from the shapes older stores wrote to the current one (FBBaseExecutor>>
	normalizeQueues): a raw transition in #pending becomes a work item, a single token
	under a suspension becomes a queue of one. Answers whether anything changed, so
	that a migration marks only what it touched. What ApptiveGrid's database migration
	runs over every instance once; the engine itself no longer reads the old shapes"
	| changed |
	changed := false.
	executor ifNotNil: [
		self executors do: [ :each | each normalizeQueues ifTrue: [ changed := true ] ] ].
	subFlowInstances ifNotNil: [ :children |
		children do: [ :each | each normalizePersistedQueues ifTrue: [ changed := true ] ] ].
	^ changed
]

{ #category : 'accessing' }
FBFlowInstance >> nextTransition [
	"the transition the next step will follow. #firstPending answers the queued work
	item that holds it, so unwrap it here - a work item is not a transition and must
	not pass as one"

	^ executor firstPending transition
]

{ #category : 'accessing' }
FBFlowInstance >> openWaitingEntries [
	"every externally reachable waiting spot open in me or in a flow instance executing
	inside me, outermost first - for monitoring, and for finding a waiting spot that
	nothing outside can reach any more.

	The same view over the chain of active instances that #suspended is over their
	executors, one level up"

	"An instance that ended holds no registry any more (#ended). The guard is for the two
	that still hold one: an instance persisted as finished before there was an end moment,
	and an instance that stopped in error - it keeps its addresses for inspection, but a
	reservation for a node it will never reach is not an open waiting spot"
	(executor notNil and: [ self atEnd ]) ifTrue: [ ^ #() ].
	^ self activeFlowInstances flatCollect: [ :each | each waitingRegistry entries ]
]

{ #category : 'accessing' }
FBFlowInstance >> parallelExecutorFrom: aNode ifAbsent: aBlock [
	"#executors is the live stack, so this can only ever answer a scope that is currently
	open - never a finished executor from an earlier iteration of an enclosing parallel
	scope, which is what the stored collection used to allow"

	^ self executors detect: [ :each | each isParallel and: [ aNode isIdenticalTo: each node ] ] ifNone: aBlock
]

{ #category : 'accessing' }
FBFlowInstance >> pending [
	^ self executor pending
]

{ #category : 'as yet unclassified' }
FBFlowInstance >> popExecutor: anExecutor [ 
	executor := anExecutor
]

{ #category : 'printing' }
FBFlowInstance >> printOn: aStream [ 
	aStream << 'flow instance id=' << id asString
]

{ #category : 'as yet unclassified' }
FBFlowInstance >> pushExecutor: anExecutor [
	"#suspendedExecutor is the only link that has to be set here: #executors is derived
	from it, so there is no second structure left to keep in agreement"

	executor := anExecutor
		flowInstance: self;
		suspendedExecutor: executor;
		yourself
]

{ #category : 'executing' }
FBFlowInstance >> registerWaitingToken: aToken suspendedAt: anObject [
	"make one waiting spot of mine reachable from outside and answer its entry. Called
	on request: being reachable is a release rather than something every wait gets, see
	FBNode>>isExternallyResumable.

	Registers here, on the instance whose executor holds the suspension - a wait inside
	a sub flow therefore belongs to the child instance, which holds no reference back to
	its caller. Reading it back goes through #waitingEntryFor:, which walks the chain"

	waitingRegistry ifNil: [ waitingRegistry := FBWaitingRegistry new ].
	^ waitingRegistry registerToken: aToken suspendedAt: anObject
]

{ #category : 'accessing' }
FBFlowInstance >> reservationAt: aNode forToken: aToken [
	"the address that already stands for a wait at aNode on aToken's strand, in me or in
	an instance executing inside me - or nil. Asked by FBBaseActivation>>waitForNode:
	withToken: so that such a wait does not mint a second address and answers this one
	instead. Walks down the chain only - a reservation in an instance above the parking
	one is not visible from here and is reconciled when it resolves instead, see
	FBWaitingReservation>>resumeIn:with:"
	^ self openWaitingEntries
		detect: [ :each | each reservesWaitAt: aNode forToken: aToken ]
		ifNone: [ nil ]
]

{ #category : 'executing' }
FBFlowInstance >> reserveWaitingSpotAt: aNode anchoredAt: aToken [
	"hand out an address for a wait that has not parked yet: the one that will be at aNode
	on the strand descending from aToken. For a link that has to go into a mail before
	the flow reaches the node that waits - the mail node sits before that node, so at the
	time the link is built there is nothing to register.

	aToken is the token of the activation asking, and it is what makes the address hit
	the right wait when the same node parks more than once: a link node inside a parallel
	scope runs per iteration and reserves per iteration. Registers on me, like a
	registration does; read back through the chain, see FBWaitingReservation"

	waitingRegistry ifNil: [ waitingRegistry := FBWaitingRegistry new ].
	^ waitingRegistry reserveAt: aNode anchoredAt: aToken
]

{ #category : 'executing' }
FBFlowInstance >> resumeWaitingAt: aNode with: aValue [
	"look for the waiting node in this instance's own executors and in those of the
	flow instances executing inside it, so that a wait modelled inside a sub flow can
	be resumed through the outermost instance. resuming is addressed by node identity
	alone, so a node waiting in more than one instance of a recursive sub flow call
	resolves to the outermost one - the same ambiguity the node already has across the
	iterations of a parallel scope. That ambiguity is why this stays the local variant
	and is not developed further: naming a waiting spot is what #signal:with: and a
	correlationId are for.

	Goes on through the same #resume:withToken:value: that #signal:with: uses, so that
	how a suspension continues is decided in one place. No token to hand over here -
	a node addressed by identity carries whatever its standing activation has"
	| holder |
	holder := self activeExecutors
		detect: [ :each | each suspended includes: aNode ]
		ifNone: [ ^ FBNodeNotWaiting signal: 'node is not currently waiting' ].
	holder resume: aNode withToken: nil value: aValue
]

{ #category : 'finalization' }
FBFlowInstance >> rootExecutor [
	^ executor rootExecutor
]

{ #category : 'accessing' }
FBFlowInstance >> scope [
    "my root scope, or nil for an instance that has no executor yet - or that was
    persisted with one before scopes came with the executor.

    deliberately a plain reader. it used to create the root scope on first read and
    assign it, which is a write on read: on an instance materialized in a read-only
    transaction that marks it dirty and signals SoilWriteOnReadOnlyTransaction, which
    left a Zinc worker hanging on an unhandled error and made
    AGExternalFlowHookTest>>testPostToExternalHook time out without ever naming a cause.
    #ensureScope creates it instead, from #initializeExecutor and from the two places that
    open a nested scope, all of them write moments. Same hazard, same resolution as
    FBFlowInstance>>metadata and FBBaseActivation>>token, whose comment names it
    'Modification on Read'"

    ^ scope
]

{ #category : 'accessing' }
FBFlowInstance >> ensureScope [
	"my root scope, created now if I have none. Only from a write moment: the executor
	coming into being, a sub flow call, an iteration of a parallel node - never from a
	reader, see #scope. An instance persisted with an executor but without a scope gets
	its root scope at the first of those that happens to it"
	^ scope ifNil: [ scope := FBScope rootOwnedBy: nil ]
]

{ #category : 'accessing' }
FBFlowInstance >> scope: aFBScope [
    scope := aFBScope
]

{ #category : 'executing' }
FBFlowInstance >> signal: aCorrelationId with: aValue [
	"the one entrance for an impulse reaching a waiting spot of mine from outside -
	a submitted form, a fired schedule, a remote callback. Resolve the address, hand
	aValue to the waiting spot it names, and answer whether anything was resumed.

	An unknown correlationId and an already consumed one both answer false and change
	nothing. That is the whole idempotency guarantee - a double submit, a redelivery out
	of the event log, a schedule firing at a wait that is long gone.

	Knows nothing about what kind of address this is: the entry resolves itself and
	decides when it is spent. A plain FBWaitingEntry names a parked wait and is spent as
	soon as it is signalled, open or not; an FBWaitingReservation names a wait that may
	not have parked yet and stays until it really resumed something. That is why the
	entry is looked up here and not taken - taking is the entry's own step.

	Does not run the flow on afterwards, the same way #resumeWaitingAt:with: does not -
	the caller decides how far to step. #resumeWaitingAt:with: stays for the local case
	of addressing a wait by node, but is not developed further: node identity cannot
	name a waiting spot, which is what a correlationId is for"

	^ self signal: aCorrelationId with: aValue ifResumed: [ :activation | ]
]

{ #category : 'executing' }
FBFlowInstance >> signal: aCorrelationId with: aValue ifResumed: aBlock [
	"#signal:with:, and aBlock gets the activation that went on when something did - the
	one taken back up, or the one minted for a parked transition. For whoever has to
	say something about that step: ApptiveGrid records who submitted on it. Answers
	whether anything was resumed, like #signal:with:; on a silent signal aBlock is not
	evaluated"

	| entry activation |
	entry := self waitingEntryFor: aCorrelationId.
	entry ifNil: [ ^ false ].
	activation := entry resumeIn: self with: aValue.
	activation ifNil: [ ^ false ].
	aBlock value: activation.
	^ true
]

{ #category : 'accessing' }
FBFlowInstance >> start [
	^ flow start
]

{ #category : 'accessing' }
FBFlowInstance >> state [
	"one of #cancelled #created #running #waiting #done #error, never nil - derived, in
	this order, from what matters: the root scope's fate, and the two definitions
	#isWaiting and #atEnd. An instance whose root scope was cancelled is #cancelled,
	whatever else it was - an abort is a decision, and it wins over an error that stood
	before it; it is #created while its root still holds nothing but the start; in
	#error as soon as any step failed; #waiting when nothing can advance without an
	impulse from outside; #done when it is over; and #running in between. A terminated
	instance (FBTerminateEvent) is #done: a modelled end, not a cancellation"

	self isCancelled ifTrue: [ ^ #cancelled ].
	(executor isNil or: [ self rootExecutor isCreated ]) ifTrue: [ ^ #created ].
	self hasErrors ifTrue: [ ^ #error ].
	self isWaiting ifTrue: [ ^ #waiting ].
	self atEnd ifTrue: [ ^ #done ].
	^ #running
]

{ #category : 'testing' }
FBFlowInstance >> isCancelled [
	"was my root scope cancelled - directly, or through the scope it is nested in, for a
	sub flow instance whose caller's scope fell?"
	^ scope notNil and: [ scope isCancelled ]
]

{ #category : 'testing' }
FBFlowInstance >> isWaiting [
	"can nothing advance me without an impulse from outside? The one definition: the
	executor on top - the only one a step ever advances - has nothing pending, and
	something is suspended in me or in an instance executing inside me. Work queued on
	an executor lower in the stack does not count: it is behind the frame on top and
	comes to run only when that frame is popped, so it advances nothing now. A sub flow
	frame answers #hasPending for its child's executor, so a wait inside a sub flow is a
	wait of mine this way, without FBSubFlowExecutor asking the child's #state and
	recursing"
	executor ifNil: [ ^ false ].
	executor hasPending ifTrue: [ ^ false ].
	^ self suspended notEmpty
]

{ #category : 'executing' }
FBFlowInstance >> step [
	self initializeExecutor.
	^ self executor step
]

{ #category : 'accessing' }
FBFlowInstance >> subFlowInstances [
    ^ subFlowInstances ifNil: [ subFlowInstances := OrderedCollection new ]
]

{ #category : 'accessing' }
FBFlowInstance >> suspended [
	"every node currently waiting in this instance or in a flow instance executing
	inside it. a caller asking what blocks this instance must see the wait even when
	it is modelled inside a sub flow, since that is what #state reports as #waiting"

	^ self activeExecutors flatCollect: [ :each | each suspended ]
]

{ #category : 'executing' }
FBFlowInstance >> takeWaitingEntryFor: aCorrelationId [
	"answer the externally reachable waiting spot under aCorrelationId and forget it, or
	nil when no instance of my chain holds one. An unknown id and an already consumed one
	give the same answer and neither is an error - that is what a resume addressed by
	correlationId rests its idempotency on"

	self activeFlowInstances do: [ :each |
		| registry |
		registry := each waitingRegistry.
		(registry entryFor: aCorrelationId) ifNotNil: [ :entry |
			registry takeEntryFor: aCorrelationId.
			^ entry ] ].
	^ nil
]

{ #category : 'accessing' }
FBFlowInstance >> waitingEntryFor: aCorrelationId [
	"the externally reachable waiting spot under aCorrelationId, in me or in a flow
	instance executing inside me, or nil. A pure read - it consumes nothing.

	Walks the chain for the same reason #resumeWaitingAt:with: searches #activeExecutors:
	a wait modelled inside a sub flow has to be reachable through the outermost instance,
	which is the one an outward address names. A remote sub flow is not in this chain and
	does not need to be - it runs as an instance of its own, under an address of its own.

	Answering nil for an id registered elsewhere is the check that the waiting spot really
	belongs to the addressed instance: the routing part of an address is useful redundancy,
	not the truth"

	self activeFlowInstances do: [ :each |
		(each waitingRegistry entryFor: aCorrelationId) ifNotNil: [ :entry | ^ entry ] ].
	^ nil
]

{ #category : 'accessing' }
FBFlowInstance >> waitingRegistry [
	"the directory of my own externally reachable waiting spots, or a fresh empty one
	when nothing has registered here yet.

	Deliberately answers a throwaway instead of creating and assigning one: assigning on
	a read marks me dirty, and on an instance materialized in a read-only transaction
	that signals SoilWriteOnReadOnlyTransaction - same hazard and same resolution as
	#metadata and #scope. So nothing may register through this getter;
	#registerWaitingToken:suspendedAt: is the path that creates the real one.

	Mine only. #waitingEntryFor: is the view across the instances executing inside me,
	the way #suspended is the view across their executors"

	^ waitingRegistry ifNil: [ FBWaitingRegistry new ]
]

{ #category : 'executing' }
FBFlowInstance >> waitingSpotsOpenedDuring: aBlock [
	"run aBlock and answer the externally reachable waiting spots that came into being
	while it ran. A collection and not a single value: an AND split into two forms leaves
	two, and the caller that turns them into links and schedules has to see both.

	This is how a correlationId reaches the outside at all. It is minted when a wait parks
	(FBBaseActivation>>waitForNode:withToken:) and nothing announces it there, so without
	this a caller could only ask #openWaitingEntries afterwards and work out which of them
	is new.

	Read over the chain of active instances rather than announced, because a wait modelled
	in a local sub flow registers on the child instance and that child holds no reference
	back to its caller - an announcement there would reach nobody watching the outermost
	instance, which is the one an outward address names. Same chain #suspended and
	#openWaitingEntries already walk.

	A difference rather than a list kept along the way, so that no second structure has to
	be held in agreement with the registry - and because a difference is still right when
	the same run consumes one waiting spot and opens another, which is what every submit
	of a multi-page form does.

	Runs nothing itself: aBlock decides how far the flow goes, be that #executeWith:, a
	series of #step, or a resume."

	| before |
	before := self openWaitingEntries asIdentitySet.
	aBlock value.
	^ self openWaitingEntries reject: [ :each | before includes: each ]
]

{ #category : 'as yet unclassified' }
FBFlowInstance >> whenAnnounced: aClass do: aBlock [
	"answers the subscription, so that it can be taken back (#failNext:)"

	announcer ifNil: [ announcer := Announcer new ].
	^ announcer when: aClass do: aBlock for: aBlock receiver
]

{ #category : 'executing' }
FBFlowInstance >> isScopeLive: aScope [
	"does anything still run or wait inside aScope? Read off the executors' bookkeeping
	rather than off a stored membership: a token of aScope - or of a scope nested in it -
	on a work item in #pending or parked for a suspension, in me or in an instance
	executing inside me. Not off the registry: an address does not keep a scope alive -
	a reservation for a wait that can no longer come is exactly what has to fall with
	the scope, and a registered wait is parked, so its token is found anyway. A token
	from before tokens carried a scope belongs to no scope and never counts"
	^ self activeExecutors anySatisfy: [ :each | each hasTokenIn: aScope ]
]

{ #category : 'executing' }
FBFlowInstance >> scopeEnded: aScope [
	"aScope is over - nothing runs or waits in it any more, see #isScopeLive: - and the
	bookkeeping of the runs inside it falls: the join states of splits that ran there,
	and the addresses that stood for waits there. An iteration of a parallel node ends
	this way (FBParallelExecutor>>closeFinishedIterations); the instance's own end drops
	everything regardless (#ended), which is also what covers bookkeeping made without
	a scope"
	joinStates ifNotNil: [
		joinStates keys do: [ :key |
			(aScope encloses: (joinStates at: key) scope) ifTrue: [ joinStates removeKey: key ] ] ].
	waitingRegistry ifNotNil: [
		waitingRegistry entries
			select: [ :each | each liesInScope: aScope ]
			thenDo: [ :each | waitingRegistry takeEntryFor: each correlationId ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> withdrawStrandsSatisfying: aBlock [
	"the core of cancellation: take every strand whose token aBlock accepts out of the
	active chain - me and the instances executing inside me - and answer the tokens
	taken. Out of the executors' queues (FBBaseExecutor>>withdrawTokensSatisfying:) and
	out of the registries: an address that stood on such a token falls, so a signal on
	it is as silent as on a consumed one. And the tokens of activations that stand
	without being queued anywhere - a parallel node whose loop is open, a sub flow node
	whose child runs - when aBlock accepts them: they are part of the strand, the loop
	starts nothing more for a cancelled fork (FBParallelExecutor>>isStrandCancelled) and
	the frame pops quietly for a cancelled call (FBSubFlowExecutor>>settleAfterWithdrawal).
	Every token taken is #cancelled; an activation on one reads that off it, stays in
	the log, and gets an FBNodeActivationCancelled.

	Then the joins' side: a token taken that stood for a branch of a pass through a
	split is a branch that will never arrive, the pass counts it, and a join that was
	only waiting for it goes on with what did arrive (#accountCancelledBranchesOf:).

	Then the executor on top of each instance is settled, innermost first: a parallel
	scope whose queue emptied moves on or stops, a sub flow frame whose child is over
	pops - things a step would have done and no step will do now. Settled even when
	nothing was taken: a parallel scope's first body seed carries no token yet
	(FBParallelExecutor>>scopeToken) and is withdrawn by nothing here, and a loop whose
	scope was just cancelled has to notice that on its own (FBParallelExecutor>>continue);
	settling an executor nothing happened to changes nothing. Whether that leaves me
	over is the caller's question: a cancelled strand ends me like any run
	(#endIfOver), a cancelled case ends me regardless of errors (#cancel)"

	| taken |
	taken := self takeStrandsSatisfying: aBlock.
	taken do: [ :token |
		token cancelled.
		token activation ifNotNil: [ :activation |
			self addEvent: (FBNodeActivationCancelled new activation: activation) ] ].
	self accountCancelledBranchesOf: taken.
	self activeFlowInstances reverseDo: [ :each |
		each executor ifNotNil: [ :top | top settleAfterWithdrawal ] ].
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> takeStrandsSatisfying: aBlock [
	"take the strands whose token aBlock accepts out of the active chain - queues, waits
	and addresses - and answer their tokens, the ones of activations standing unqueued
	among them. Only the taking: what becomes of them is the caller's business
	(#withdrawStrandsSatisfying:, #rewindTo:)"

	| taken |
	taken := OrderedCollection new.
	self activeFlowInstances do: [ :each |
		each executors do: [ :executor | taken addAll: (executor withdrawTokensSatisfying: aBlock) ].
		each dropWaitingAddressesOnTokensSatisfying: aBlock ].
	self activeFlowInstances do: [ :each |
		each activations do: [ :activation |
			activation isDone ifFalse: [
				| token |
				token := activation token.
				(token isCancelled not and: [ (taken includes: token) not and: [ aBlock value: token ] ])
					ifTrue: [ taken add: token ] ] ] ].
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> accountCancelledBranchesOf: tokens [
	"the joins' side of a withdrawal. Every token taken that was the front of a branch
	of a pass through a split (FBToken>>isFrontOfItsPass) is a branch that will never
	arrive at the join: the pass counts it (FBSplitExecution>>branchCancelled), and each
	pass touched is settled once - a join of it that only waited for what fell goes on
	now, and a pass with nothing left is gone for the enclosing one (#settlePass:).
	The policy behind it: a branch taken back is a branch that does not come, the join
	goes on with the rest; cancelling one branch of a split is not cancelling the split"
	| passes |
	passes := OrderedCollection new.
	tokens do: [ :each |
		each isFrontOfItsPass ifTrue: [
			each split branchCancelled.
			(passes includes: each split) ifFalse: [ passes add: each split ] ] ].
	passes do: [ :each | self settlePass: each ]
]

{ #category : 'cancelling' }
FBFlowInstance >> settlePass: aPass [
	"aPass lost a branch. A join state of it that can go on now (FBJoinState>>canRelease)
	is released on the executor that ran its last arrival - where the join stands, not
	whatever frame is on top of me at this moment; the join's outgoing are queued there
	and run when that executor runs again. Within a step the next arrival would have
	found the count, but none is coming for this. A join whose token lives in a
	cancelled scope is left alone: nothing queues there, and its state falls with the
	scope.

	A pass with every branch taken back and no arrival releases nothing - its join never
	ran, and the branch that led into the split is over for the enclosing pass as well:
	that one counts it and is settled in turn, up to the outermost, where a strand that
	vanished is just that. Join states are looked up along the chain: a pass lives in the
	instance whose split ran it, which may be a sub flow of mine"
	| states |
	states := self activeFlowInstances flatCollect: [ :each | each joinStatesOf: aPass ].
	states do: [ :each |
		(each canRelease and: [ each lastArrival token isInCancelledScope not ])
			ifTrue: [ each releaseOn: each lastArrival executor ] ].
	(aPass isExhausted and: [ states allSatisfy: [ :each | each arrived isEmpty ] ]) ifTrue: [
		aPass outer ifNotNil: [ :outer |
			outer branchCancelled.
			self settlePass: outer ] ]
]

{ #category : 'executing' }
FBFlowInstance >> joinStatesOf: aPass [
	"the join states my joins keep for aPass - one per join node the pass's branches
	reached, none once the pass's scope or I ended"
	joinStates ifNil: [ ^ #() ].
	^ joinStates values select: [ :each | each split == aPass ]
]

{ #category : 'cancelling' }
FBFlowInstance >> endIfOver [
	"end the way any run ends, if the last withdrawal left me over and nothing failed -
	see #activateProtected:, which does the same after a step"
	(self atEnd and: [ self hasErrors not ]) ifTrue: [ self ended ]
]

{ #category : 'cancelling' }
FBFlowInstance >> dropWaitingAddressesOnTokensSatisfying: aBlock [
	"my own registry only, like every registry step: an address stands on the token of
	the instance that registered it"
	waitingRegistry ifNil: [ ^ self ].
	(waitingRegistry entries select: [ :each | each tokenSatisfies: aBlock ])
		do: [ :each | waitingRegistry takeEntryFor: each correlationId ]
]

{ #category : 'cancelling' }
FBFlowInstance >> cancelStrand: aToken [
	"cancel one strand of execution: aToken and everything that descends from it -
	through FBToken>>parent, which FBFlowInstance>>descendFrom: continues into a called
	sub flow. Its queued work, its waits and its addresses fall (#withdrawStrandsSatisfying:),
	its tokens read #cancelled, and the log gets one FBStrandCancelled for the operation
	and an FBNodeActivationCancelled for every activation that stood on a wait taken.
	Answers the tokens taken - empty, and without a trace, when nothing of the strand
	was left: cancelling twice is cancelling once.

	aToken itself may stand on no queue at all: the token of an activation that is still
	running - a parallel node whose loop is open, a sub flow node whose child runs. That
	activation is part of the strand and falls with it (#withdrawStrandsSatisfying: takes
	standing activations as well); an activation already done is history, its token stays
	as it is - the strand from there on is what falls.

	This is Cancel Activity (WCP-19), and the selection an abbrechender Join makes over
	its siblings. A join a cancelled branch was heading to knows (FBJoinState>>canRelease)"

	| taken |
	taken := self withdrawStrandsSatisfying: [ :each | each == aToken or: [ each hasAncestor: aToken ] ].
	taken ifEmpty: [ ^ taken ].
	self addEvent: (FBStrandCancelled new token: aToken).
	self endIfOver.
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> decideDeferredChoiceWonBy: aToken [
	"a wait on aToken's strand goes on. Every deferred choice along its ancestry that is
	not decided yet is decided by it: the branch aToken lies on is the winner, the other
	branches fall (#decideDeferredChoice:wonBy:). Along the ancestry rather than off
	aToken's own pass: a wait inside a sub flow a branch called carries no pass of its
	own, and a choice nested in a branch of another decides the outer one as well - the
	outer branch has gone on. Sent from the one continuation path
	(FBBaseExecutor>>resume:withToken:value:) and by a condition wait that holds at once
	(FBWaitForConditionBehavior); a strand that lies on no choice is left alone.
	Answers the tokens taken"

	| taken current |
	taken := OrderedCollection new.
	current := aToken.
	[ current notNil ] whileTrue: [
		current split ifNotNil: [ :pass |
			(pass node notNil and: [ pass node isDeferredChoice and: [ pass isDecided not ] ]) ifTrue: [
				taken addAll: ((pass origin activation ifNil: [ self ] ifNotNil: [ :origin | origin instance ])
					decideDeferredChoice: pass wonBy: (pass branchOf: current)) ] ].
		current := current parent ].
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> decideDeferredChoice: aPass wonBy: aBranchToken [
	"aPass - a pass through an FBDeferredChoice - is decided: the branch beginning with
	aBranchToken goes on, everything else that descends from the choice falls, queued or
	parked, standing in a loop or a sub flow, in me or in an instance executing inside me
	(#withdrawStrandsSatisfying:). Recorded once as an FBDeferredChoiceDecided; the
	strands taken leave their own traces. Asked of the instance the choice ran in"
	aPass decide.
	self addEvent: (FBDeferredChoiceDecided new choice: aPass node winner: aBranchToken).
	^ self withdrawStrandsSatisfying: [ :each |
		(each hasAncestor: aPass origin) and: [
			each ~~ aBranchToken and: [ (each hasAncestor: aBranchToken) not ] ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> cancelScope: aScope [
	"cancel a region of me: aScope is marked, and from then on nothing runs or is taken
	in there (FBScope>>isCancelled, enforced in FBBaseExecutor>>addPending:withToken: and
	FBBaseActivation>>waitForNode:withToken:); then every strand living in it or in a
	scope nested in it is taken back (#withdrawStrandsSatisfying:). For my root scope the
	selection is everything in the chain, so that strands from before tokens carried a
	scope fall too. One FBScopeCancelled records it. Answers the tokens taken; a scope
	already cancelled, on its own or through its outer, answers empty and leaves no trace.

	Cancel Region (WCP-25) on a region's scope and Cancel Multiple Instance Activity
	(WCP-26) on iteration scopes are this; Cancel Case (WCP-20) is #cancel"

	| taken |
	aScope isCancelled ifTrue: [ ^ #() ].
	aScope cancelled.
	self addEvent: (FBScopeCancelled new scope: aScope).
	taken := self withdrawStrandsSatisfying: (aScope == scope
		ifTrue: [ [ :each | true ] ]
		ifFalse: [ [ :each | aScope encloses: each scope ] ]).
	aScope == scope ifFalse: [ self endIfOver ].
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> cancelIterationsOf: aParallelNode [
	"Cancel Multiple Instance Activity (WCP-26) on aParallelNode's running loop: the
	iterations still running or waiting are cancelled, no further one starts, and the
	loop completes with what arrived - the flow goes on behind it
	(FBParallelExecutor>>cancelRemainingIterations). Answers the tokens taken. A node
	that is not looping right now - before its first iteration or after its last, or
	looping in a sub flow of mine rather than in me - answers empty and leaves no trace"
	executor ifNil: [ ^ #() ].
	^ (self parallelExecutorFrom: aParallelNode ifAbsent: [ ^ #() ]) cancelRemainingIterations
]

{ #category : 'cancelling' }
FBFlowInstance >> cancel [
	"Cancel Case (WCP-20): cancel my root scope, and with it everything that runs or
	waits in me, and end - regardless of steps that failed before, an abort is a
	decision. I read #cancelled from then on; a late signal or a second cancel is
	silent. An instance that has not run yet gets its root scope for this - it has
	been cancelled before it started, and says so. An instance that is over already -
	done, or cancelled before - is left as it is: cancelling a finished case is
	nothing, and it must not turn a #done into a #cancelled after the fact"

	self hasEnded ifTrue: [ ^ #() ].
	self ensureScope.
	^ [ self cancelScope: scope ] ensure: [
		(executor isNil or: [ self atEnd ]) ifTrue: [ self ended ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> terminateExcept: aToken [
	"Explicit Termination (WCP-43), from inside: take every strand back except the one
	aToken is on - the one that reached the FBTerminateEvent and decided. The root
	scope stays as it is and I end as #done, a modelled end; the caller's activation is
	running inside #activateProtected:, which ends me once it is through, so nothing
	ends me here. Recorded as an FBFlowInstanceTerminated"

	| taken |
	taken := self withdrawStrandsSatisfying: [ :each | each ~~ aToken ].
	self addEvent: FBFlowInstanceTerminated new.
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> rewindTo: anActivation [
	"take me back to before anActivation: its token and everything descending from it
	falls as in a cancellation, but is forgotten rather than recorded - the activations
	on those tokens are removed. The step is queued again on a fresh token in place of
	the old one, so the next step runs the node with what its predecessor produced; a
	node that requires a trigger is parked for it again. An ended instance is running
	again. Answers the tokens that fell.

	anActivation may lie inside a loop or a sub flow, also in one of the instances a sub
	flow call of mine ran in. Then the rewind goes to what opened it and the whole loop
	or call runs again, see #rewindTargetFor:. A loop or call still open is closed
	without going on (#closeFramesOpenedBy:), and the instances of the calls that fell
	are forgotten.

	Across splits and joins: where a join falls, or the step is one of its arrivals,
	what it released falls too, whichever branch it went on from
	(#activationsSatisfying:closingOverJoins:). The other branches keep their arrivals
	and do not run again; the join waits for the rewound branch and releases anew
	(#restoreJoinStatesAfterRewindOf:with:selection:). A rewind to before a split
	forgets the whole pass.

	Signals FBRewindNotSupported, before anything is changed, for a cancelled instance
	or a sub flow instance, and for a step on a branch that was taken back (a cancelled
	strand, a loser of a deferred choice)"

	| target token arrivals falls fallen children forgotten transition taken fresh |
	target := self rewindTargetFor: anActivation.
	token := target token.
	arrivals := OrderedCollection new.
	falls := [ :each |
	         each == token or: [
		         (each hasAncestor: token) or: [ arrivals anySatisfy: [ :arrival | each hasAncestor: arrival ] ] ] ].
	fallen := self activationsSatisfying: falls closingOverJoins: arrivals.
	children := self subFlowInstancesSatisfying: falls calledBy: fallen.
	forgotten := OrderedCollection withAll: fallen.
	children do: [ :child |
		child allFlowInstances do: [ :each | forgotten addAll: each activations ] ].
	self checkRewindOf: token with: forgotten selection: falls.
	transition := self transitionInto: target.

	taken := self takeStrandsSatisfying: falls.
	forgotten do: [ :each | (taken includes: each token) ifFalse: [ taken add: each token ] ].
	taken do: [ :each | each cancelled ].
	"closing reads the activations that opened the frames, so it comes before they go"
	self closeFramesOpenedBy: forgotten.
	activations removeAllSuchThat: [ :each | fallen identityIncludes: each ].
	children ifNotEmpty: [
		subFlowInstances removeAllSuchThat: [ :each | children identityIncludes: each ] ].
	events removeAllSuchThat: [ :each | each isKindOf: FBFlowInstanceEnded ].
	self restoreJoinStatesAfterRewindOf: token with: fallen selection: falls.

	fresh := FBToken new
		         parent: token parent;
		         split: token split;
		         scope: token scope;
		         yourself.
	transition target requiresTrigger
		ifTrue: [ token parent activation waitForNode: transition withToken: fresh ]
		ifFalse: [ self rootExecutor addPending: transition withToken: fresh ].
	self addEvent: (FBStrandRewound new token: token).
	^ taken
]

{ #category : 'cancelling' }
FBFlowInstance >> rewindTargetFor: anActivation [
	"the activation #rewindTo: anActivation goes back to - what will run again. It is
	anActivation itself where that lies in my root scope. Inside an iteration of a
	parallel node or inside a sub flow it is the activation that opened the outermost of
	these scopes, the parallel node's or the call's; the join closing a loop stands for
	the loop as well. Changes nothing. Signals FBRewindNotSupported for an activation
	that is neither mine nor of a sub flow call of mine"

	| target token |
	(self allFlowInstances anySatisfy: [ :each | each activations identityIncludes: anActivation ]) ifFalse: [
		FBRewindNotSupported signal: 'not an activation of this instance' ].
	target := anActivation.
	token := anActivation token.
	[ token notNil and: [ token scope ~~ scope ] ] whileTrue: [
		token := token parent.
		target := token ifNotNil: [ token activation ] ].
	(target notNil and: [ target node isKindOf: FBParallelJoinNode ]) ifTrue: [
		target := target token parent ifNotNil: [ :fork | fork activation ] ].
	(target notNil and: [ self activations identityIncludes: target ]) ifFalse: [
		FBRewindNotSupported signal: 'what opened the scope of the activation is unknown' ].
	^ target
]

{ #category : 'cancelling' }
FBFlowInstance >> subFlowInstancesSatisfying: aBlock calledBy: someActivations [
	"the instances of my sub flow calls that fall with the tokens aBlock accepts. A call
	taken back before its instance took a step left nothing to tell it by; that one is
	told by its scope, among the calls in someActivations"

	^ (subFlowInstances ifNil: [ #() ]) select: [ :child |
		  (child holdsStrandSatisfying: aBlock) or: [
			  (child holdsStrandSatisfying: [ :each | true ]) not and: [
				  someActivations anySatisfy: [ :call |
					  (call node isIdenticalTo: child scope ownerNode) and: [ call token scope == child scope outer ] ] ] ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> holdsStrandSatisfying: aBlock [
	"does an activation, a queued step or a wait of mine stand on a token aBlock accepts?"

	^ (self activations anySatisfy: [ :each | aBlock value: each token ]) or: [
		  self executors anySatisfy: [ :each | (each tokensSatisfying: aBlock) notEmpty ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> closeFramesOpenedBy: someActivations [
	"close the loops and sub flow calls one of someActivations opened, innermost first.
	Their strands are taken and their tokens cancelled, so each frame pops the way it
	does after a cancellation, without a result and without going on; popping one lets
	the loop around it close in turn"

	self activeFlowInstances reverseDo: [ :each |
		| top |
		top := each executor.
		(top notNil and: [ someActivations identityIncludes: top openingActivation ]) ifTrue: [
			top settleAfterWithdrawal ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> activationsSatisfying: aBlock closingOverJoins: arrivals [
	"the activations on the tokens aBlock accepts, closed over the joins among them. A
	join goes on from whichever branch arrived last, so behind a join that falls - or one
	of whose arrivals does - the strand can hang on the token of another arrival. The
	tokens of all arrivals sharing a pass with a fallen join are added to arrivals, which
	aBlock reads to take their descendants as well - not the arrivals themselves. Asked
	of the activations rather than of the join states, which an ended instance no longer
	has; only the releasing arrival has descendants"

	| fallen found |
	[
	fallen := self activations select: [ :each | aBlock value: each token ].
	found := ((self joinActivationsSharingAPassWith: fallen) collect: [ :each | each token ])
		         reject: [ :each | arrivals identityIncludes: each ].
	arrivals addAll: found.
	found isEmpty ] whileFalse.
	^ fallen
]

{ #category : 'cancelling' }
FBFlowInstance >> joinActivationsSharingAPassWith: someActivations [
	"my activations of a join that someActivations hold an arrival of, for the same pass"

	| joins |
	joins := someActivations select: [ :each | each node collectsArrivals ].
	^ self activations select: [ :each |
		  joins anySatisfy: [ :join |
			  (each node isIdenticalTo: join node) and: [ each token split == join token split ] ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> checkRewindOf: aToken with: fallenActivations selection: aBlock [
	"signal FBRewindNotSupported unless #rewindTo: can take aToken's strand back as a
	whole. Changes nothing"

	| tokens pass |
	(scope notNil and: [ scope outer isNil and: [ scope isCancelled not ] ]) ifFalse: [
		FBRewindNotSupported signal: 'a cancelled instance or a sub flow instance cannot be rewound' ].
	tokens := OrderedCollection with: aToken.
	tokens addAll: (fallenActivations collect: [ :each | each token ]).
	self activeExecutors do: [ :each | tokens addAll: (each tokensSatisfying: aBlock) ].
	self checkFramesOpenedBy: fallenActivations selection: aBlock.
	(tokens anySatisfy: [ :each | each split notNil and: [ each split origin isNil ] ]) ifTrue: [
		FBRewindNotSupported signal: 'where the split of a branch ran is unknown' ].
	pass := aToken split.
	[ pass notNil ] whileTrue: [
		pass origin ifNil: [ FBRewindNotSupported signal: 'where the split of a branch ran is unknown' ].
		((aBlock value: pass origin) not and: [ self isBranchOf: pass takenBackAround: aToken ]) ifTrue: [
			FBRewindNotSupported signal: 'a step on a branch that was taken back cannot be rewound' ].
		pass := pass outer ]
]

{ #category : 'cancelling' }
FBFlowInstance >> checkFramesOpenedBy: fallenActivations selection: aBlock [
	"signal FBRewindNotSupported unless the open loops and calls that fall can be closed
	without taking anything else along. Work of another strand may have ended up in such
	a frame, or a frame of another strand on top of it - a wait resumed while the frame
	was open. Changes nothing"

	self activeFlowInstances do: [ :instance |
		| falling |
		falling := false.
		instance executors do: [ :frame |
			(fallenActivations identityIncludes: frame openingActivation)
				ifTrue: [
					falling := true.
					(frame tokensSatisfying: [ :each | (aBlock value: each) not ]) ifNotEmpty: [
						FBRewindNotSupported signal: 'another strand has work inside an open loop or sub flow' ] ]
				ifFalse: [
					falling ifTrue: [
						FBRewindNotSupported signal: 'another strand runs on top of an open loop or sub flow' ] ] ] ]
]

{ #category : 'cancelling' }
FBFlowInstance >> isBranchOf: aPass takenBackAround: aToken [
	"was the branch of aPass that aToken lies on taken back? The pass only counts its
	cancelled branches, it does not name them, so ask what is left of this one: a branch
	that was not taken back still has a token queued or parked, or it reached the join,
	an end or an error. Rewinding a branch the pass counts as never coming would let the
	join release without waiting for it, or swallow it behind a join released already"

	| branch onBranch |
	aPass cancelledBranches = 0 ifTrue: [ ^ false ].
	branch := aPass branchOf: aToken.
	onBranch := [ :each | each == branch or: [ each hasAncestor: branch ] ].
	(self activeExecutors anySatisfy: [ :each | (each tokensSatisfying: onBranch) notEmpty ]) ifTrue: [ ^ false ].
	^ (self activations anySatisfy: [ :each |
		   (onBranch value: each token) and: [
			   (each hasError and: [ each token isCancelled not ]) or: [
				   each node isFlowTerminal or: [ each node collectsArrivals and: [ each token split == aPass ] ] ] ] ]) not
]

{ #category : 'cancelling' }
FBFlowInstance >> restoreJoinStatesAfterRewindOf: aToken with: fallenActivations selection: aBlock [
	"bring the join states in line with the activations left after a rewind. A state of a
	pass that was opened among what fell is gone with it. A join that lost an arrival, or
	released into what fell, collects again with the arrivals that are left. And the
	passes aToken lies in get back a state that is missing - the instance had ended - so
	that the branch coming again finds the others there. #cancelledBranches stays: a
	rewound branch comes again"

	| pass |
	joinStates ifNotNil: [
		joinStates keys do: [ :key |
			| split |
			split := (joinStates at: key) split.
			(split notNil and: [ split origin notNil and: [ aBlock value: split origin ] ]) ifTrue: [
				joinStates removeKey: key ] ] ].
	fallenActivations do: [ :each |
		| split |
		split := each token split.
		(each node collectsArrivals and: [ split isNil or: [ (aBlock value: split origin) not ] ]) ifTrue: [
			self collectAgainAt: each ] ].
	pass := aToken split.
	[ pass notNil ] whileTrue: [
		(aBlock value: pass origin) ifFalse: [
			(self activations select: [ :each | each node collectsArrivals and: [ each token split == pass ] ])
				do: [ :each |
					(self joinStatesOf: pass) detect: [ :state | state joinNode isIdenticalTo: each node ] ifNone: [
						self collectAgainAt: each ] ] ].
		pass := pass outer ]
]

{ #category : 'cancelling' }
FBFlowInstance >> collectAgainAt: aJoinActivation [
	"set the join state of aJoinActivation's join and pass to the arrivals my activations
	still hold, not released, and make the state if it is missing. An arrival's activation
	gets back what it arrived with - the releasing one held the join's merged output
	instead. Nothing is made where no arrival is left"

	| node pass remaining state |
	node := aJoinActivation node.
	pass := aJoinActivation token split.
	remaining := self activations select: [ :each |
		             (each node isIdenticalTo: node) and: [ each token split == pass ] ].
	(remaining isEmpty and: [ (self hasJoinStateFor: node split: pass) not ]) ifTrue: [ ^ self ].
	state := self
		         joinStateFor: node
		         split: pass
		         inScope: aJoinActivation token scope.
	state arrived: Dictionary new.
	remaining do: [ :each |
		each value: each argument.
		state arrived at: each token parent put: each argument ].
	state
		lastArrival: (remaining isEmpty ifFalse: [ remaining last ]);
		released: false
]

{ #category : 'cancelling' }
FBFlowInstance >> hasJoinStateFor: aNode split: aSplitExecution [
	joinStates ifNil: [ ^ false ].
	^ joinStates includesKey: { aNode. aSplitExecution }
]

{ #category : 'cancelling' }
FBFlowInstance >> transitionInto: anActivation [
	"the transition anActivation arrived by, told by the node of its predecessor - for
	the start node the start itself. Signals FBRewindNotSupported when the predecessor
	cannot be told"

	| node source |
	node := anActivation node.
	(node isIdenticalTo: self start) ifTrue: [ ^ self start ].
	source := anActivation sourceNode ifNil: [
		          FBRewindNotSupported signal: 'the predecessor of the activation is unknown' ].
	^ node incoming
		  detect: [ :each | each source isIdenticalTo: source ]
		  ifNone: [
			  (node isIdenticalTo: anActivation executor impliedContinuationNode)
				  ifTrue: [ anActivation executor impliedTransitionFrom: source ]
				  ifFalse: [ FBRewindNotSupported signal: 'no transition leads from the predecessor to the activation' ] ]
]

{ #category : 'testing' }
FBFlowInstance >> hasEnded [
	"have I ended - the moment recorded once, see #ended? Read off the log rather than a
	flag: a cancellation may end me from outside a step and a step may find me over
	right after, and only one of them may record it"
	^ events notNil and: [ events anySatisfy: [ :each | each isKindOf: FBFlowInstanceEnded ] ]
]
