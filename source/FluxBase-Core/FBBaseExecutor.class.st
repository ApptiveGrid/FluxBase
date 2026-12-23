Class {
	#name : 'FBBaseExecutor',
	#superclass : 'Object',
	#instVars : [
		'flowInstance',
		'pending',
		'suspended',
		'suspendedExecutor',
		'impliedContinuationNode',
		'impliedTransition',
		'suspendedTokens'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'executing' }
FBBaseExecutor >> activate: activation [
	self activations add: activation.
	flowInstance activateProtected: activation 
]

{ #category : 'as yet unclassified' }
FBBaseExecutor >> activationBefore: aFBActivation [ 

	^ self activations before: aFBActivation 
]

{ #category : 'accessing' }
FBBaseExecutor >> activationClass [
	^ flowInstance activationClass
]

{ #category : 'accessing' }
FBBaseExecutor >> activationOf: aFBNode [
	^ (self activations reverse 
				detect: [ :each | aFBNode isIdenticalTo: each node ]).
]

{ #category : 'accessing' }
FBBaseExecutor >> activations [
	^ flowInstance activations
]

{ #category : 'adding' }
FBBaseExecutor >> addEvent: anEvent [ 
	flowInstance addEvent: anEvent 
]

{ #category : 'adding' }
FBBaseExecutor >> addPending: aTransition [
	^ self addPending: aTransition withToken: nil
]

{ #category : 'accessing' }
FBBaseExecutor >> addPending: aTransition withToken: aToken [
	"a transition on its own is not enough to schedule work: the token carries the
	branch identity a join reads later (see FBWorkItem and FBToken), so it has to
	travel through the queue together with the transition rather than be recreated
	at the far end. Every executor queues this way - #pending is the executor's own
	bookkeeping, the token belongs to the flow instance's execution, and queueing is
	the one place the two meet.

	A token whose scope was cancelled queues nothing: the strand is over
	(FBScope>>isCancelled). This is what keeps a frame that pops after a cancellation,
	or a step that was already running, from starting work in a scope that is gone -
	the token is marked so the activation it came from reads #cancelled"

	(aToken notNil and: [ aToken isInCancelledScope ]) ifTrue: [ ^ aToken cancelled ].
	pending add: (FBWorkItem new
			 transition: aTransition;
			 token: aToken;
			 yourself)
]

{ #category : 'accessing' }
FBBaseExecutor >> addWaiting: aNode [
	self addWaiting: aNode withToken: nil
]

{ #category : 'accessing' }
FBBaseExecutor >> addWaiting: aNode withToken: aToken [
	"aToken is remembered alongside the suspension rather than wrapped into it, so
	#suspended stays a plain collection of whatever was suspended - callers read its
	elements as transitions (#target/#source) or as nodes (#includes:/#remove:) all
	over both FluxBase and ApptiveBase, and none of them has to change.

	One suspended object can hold several tokens, hence a queue per key rather than a
	single slot. #suspended takes duplicates and the same object really is suspended
	repeatedly: a parallel scope runs every iteration in one executor, so a
	trigger-requiring node inside it suspends the very same transition once per
	iteration. A single slot let the second suspension overwrite the first, and a
	resume that finds no token builds an activation without a #splitId - see
	FBBaseActivation>>waitForNode:withToken: and
	FBParallelExecutorTest>>testEverySuspensionOfOneTransitionKeepsItsOwnToken."
	suspended add: aNode.
	aToken ifNotNil: [
		suspendedTokens ifNil: [ suspendedTokens := Dictionary new ].
		(suspendedTokens at: aNode ifAbsentPut: [ OrderedCollection new ])
			add: aToken ]
]

{ #category : 'services' }
FBBaseExecutor >> buildImpliedContinuationNode [
	"the node a dead-ending activation implicitly continues to when this
	executor is the current one - a plain flow end by default (used by
	FBFlowExecutor, the root/outermost case); FBParallelExecutor overrides
	this to answer an implicit join for its own scope instead"

	^ FBEndEvent new
]

{ #category : 'accessing' }
FBBaseExecutor >> firstPending [
	"the next queued work item - not its transition. Callers that want the transition
	ask the work item for it, see FBFlowInstance>>nextTransition"

	^ pending first
]

{ #category : 'accessing' }
FBBaseExecutor >> flow [
	^ flowInstance flow
]

{ #category : 'accessing' }
FBBaseExecutor >> flowInstance [

	^ flowInstance
]

{ #category : 'accessing' }
FBBaseExecutor >> flowInstance: aFBFlowInstance [ 
	flowInstance := aFBFlowInstance.

]

{ #category : 'testing' }
FBBaseExecutor >> hasPending [
	^ pending notEmpty 
]

{ #category : 'accessing' }
FBBaseExecutor >> impliedContinuationNode [
	^ impliedContinuationNode ifNil: [
		  impliedContinuationNode := self buildImpliedContinuationNode ]
]

{ #category : 'services' }
FBBaseExecutor >> impliedTransition [
	"a single, lazily-created, ad-hoc, never-persisted transition to this
	executor's implied continuation node, reused (with its #source
	reassigned per call, see #impliedTransitionFrom:) for this executor's
	whole lifetime. sharing *one* transition object - rather than one per
	distinct source node - is what makes e.g. every iteration of a
	parallel scope's loop body funnel into the *same* implicit join
	activation, exactly like an explicit join would
	(FBParallelExecutor>>newActivation:'s activation cache is keyed by
	transition identity). safe only because each dead-end is resolved and
	fully consumed (queued via #addPending: and processed by the very next
	#step) before the next one can reassign #source - see
	FBNode>>effectiveOutgoingFor:. never call #attach/#addTo: on it: it
	must never be wired into any real node's own (possibly persistent,
	definition-level) #outgoing"

	^ impliedTransition ifNil: [
		  impliedTransition := FBTransition new
			                        target: self impliedContinuationNode ]
]

{ #category : 'services' }
FBBaseExecutor >> impliedTransitionFrom: aFBNode [
	^ self impliedTransition source: aFBNode; yourself
]

{ #category : 'initialization' }
FBBaseExecutor >> initialize [ 
	super initialize.
	pending := OrderedCollection new.
	suspended := OrderedCollection new
]

{ #category : 'testing' }
FBBaseExecutor >> isCreated [
	^ (pending size = 1) and: [ pending first transition isIdenticalTo: flowInstance start ]
]

{ #category : 'accessing' }
FBBaseExecutor >> isDone [
	^ pending isEmpty & suspended isEmpty
]

{ #category : 'testing' }
FBBaseExecutor >> isParallel [

	^ false
]

{ #category : 'testing' }
FBBaseExecutor >> isRunning [
	^ pending notEmpty
]

{ #category : 'testing' }
FBBaseExecutor >> isSubFlow [

	^ false
]

{ #category : 'testing' }
FBBaseExecutor >> isWaiting [
	^ pending isEmpty & suspended notEmpty
]

{ #category : 'accessing' }
FBBaseExecutor >> lastValueOf: aFBNode [
	^ (self activationOf: aFBNode) value.
]

{ #category : 'accessing' }
FBBaseExecutor >> takeTokenForSuspended: anObject [
	"answer and forget one token stored for anObject, or nil if there is none - which
	is also the case for executors persisted before #suspendedTokens existed, hence
	the nil guard rather than a lazy initialization (a lazy one would mark the executor
	dirty on a pure read, see FBBaseActivation>>token).

	anObject is whatever #addWaiting:withToken: put into #suspended, and that is read
	as a transition or as a node depending on the layer - ApptiveBase suspends
	transitions - so there is no one class to name it after. The lookup compares with #=, which
	for a node or a transition is identity seen through a proxy, so it finds the
	object that was suspended or its stand-in. A queue persisted as an
	IdentityDictionary keeps comparing by identity until it is replaced.

	Oldest first: the tokens of one object are a queue (see #addWaiting:withToken:) and
	#suspended holds its suspensions in the order they happened, so a resume that takes
	one out of #suspended has to take the matching one from the front here."

	^ self takeTokenForSuspended: anObject satisfying: [ :each | true ]
]

{ #category : 'accessing' }
FBBaseExecutor >> tokenForSuspended: anObject satisfying: aBlock [
	"the first token stored for anObject that aBlock accepts, left where it is - the one
	#takeTokenForSuspended:satisfying: would take. For a look before the taking
	(#resume:withToken:value:)"
	suspendedTokens ifNil: [ ^ nil ].
	^ (suspendedTokens at: anObject ifAbsent: [ ^ nil ]) detect: aBlock ifNone: [ nil ]
]

{ #category : 'accessing' }
FBBaseExecutor >> takeTokenForSuspended: anObject satisfying: aBlock [
	"answer and forget the first token stored for anObject that aBlock accepts, or nil.

	The unary variant asks for any of them, oldest first, which is what a resume that does
	not name a strand means. A reservation does name one - it knows the token it was handed
	out under - and has to have that one out of the queue rather than whichever is oldest:
	two iterations of a parallel scope park the same transition, and taking the wrong token
	leaves the other iteration with a token that is not its own.

	Same reason a registry entry passes its own token as the criterion instead of relying
	on oldest-first. That was the one loose end left when #resume:withToken:value: was
	built (2026-09-07): a suspension registered next to an unregistered one of the same
	object had the wrong token taken off the queue."

	| tokens token |
	suspendedTokens ifNil: [ ^ nil ].
	tokens := suspendedTokens at: anObject ifAbsent: [ ^ nil ].
	token := tokens detect: aBlock ifNone: [ ^ nil ].
	tokens remove: token.
	tokens ifEmpty: [ suspendedTokens removeKey: anObject ].
	^ token
]

{ #category : 'accessing' }
FBBaseExecutor >> openingActivation [
	"the activation whose loop or call I am the frame of, nil for the root executor"

	^ nil
]

{ #category : 'accessing' }
FBBaseExecutor >> pending [
	^ pending
]

{ #category : 'accessing' }
FBBaseExecutor >> popThenResume: aBlock [
	"pop this executor off the flow instance's executor stack, run aBlock while the
	parent executor is already current, and only then notify the parent to resume.
	callers that need to enqueue a continuation transition as part of popping (e.g.
	FBParallelJoinNodeBehavior) must do so from aBlock: if it happened after the
	parent's resumeAfter: instead, a parent parallel executor would already have
	eagerly advanced to its next iteration (see FBParallelExecutor>>continue), and
	the continuation would race against - and lose to - that next iteration"
	| parent |
	parent := suspendedExecutor.
	flowInstance popExecutor: parent.
	aBlock value.
	parent ifNotNil: [
		parent resumeAfter: self ]
]

{ #category : 'executing' }
FBBaseExecutor >> resume: aSuspension withToken: aToken value: aValue [
	"take one suspension out of my bookkeeping and let it go on with aValue. The one way
	a suspension is continued - by an impulse from outside (FBWaitingEntry,
	FBWaitingReservation), by a resume addressed by node (FBFlowInstance>>
	resumeWaitingAt:with:) and by ApptiveGrid's own ways of picking a suspension - so that
	everything a continuation has to clear is cleared here and nowhere else.

	How it goes on is aSuspension's own answer, not a test made here: #suspended holds
	transitions and nodes side by side by design (see #addWaiting:withToken:), and the
	two continue differently - a transition's target was never activated and gets a
	fresh activation, a node that parked inside its own execution still has one. So
	FBTransition and FBNode each implement #resumeIn:withToken:value:.

	The registry entry of the wait that goes on falls with it: a wait that is over has no
	address any more, whichever way it was continued. The entry of that wait, not every
	entry naming aSuspension - two iterations of a parallel scope park the very same
	transition or node, each with an entry on its own token, and the first one resumed
	must not take the second one's address with it (that is what it did until 2026-09-10:
	the second link answered a silent false while its token still waited). Which entry is
	the wait's is told by the token, so the token is taken first and the entry dropped
	after it, by token; only a resume that ends up with no token at all - a suspension
	parked before tokens were kept - drops every entry of the suspension, as there is
	nothing to tell them apart by. Asked of my own instance's registry, not through
	#openWaitingEntries - the entry was registered on the instance whose executor holds
	the suspension (FBBaseActivation>>waitForNode:withToken:), and #openWaitingEntries
	answers openness, which is momentarily false in the middle of a resume: between
	removing the last suspension and activating what it goes on with, nothing is pending
	and nothing suspended, and #isDone is true. A reservation is not an entry of the
	suspension and stays, see FBWaitingAddress>>matchesSuspension:.

	aToken is the token to go on with AND the one to take off the queue - it is looked up
	by identity through #takeTokenForSuspended:satisfying:, so a suspension registered
	next to an unregistered one of the same object no longer costs the other its token.
	Passing nil means 'whichever, oldest first', and the one taken is then the one the
	wait goes on with: a transition parked behind a split gateway has its #splitId only
	there, and a fresh activation without it would never complete the join. A named
	token that is no longer on the queue - a reservation took it before calling here -
	is still the one to go on with.

	Answers the activation that goes on - the one taken back up, or the one minted -
	so that whoever resumed can say something about it: ApptiveGrid records who
	submitted on it"

	| token |
	token := aToken ifNil: [ self tokenForSuspended: aSuspension satisfying: [ :each | true ] ].
	"a wait going on is what decides a deferred choice its strand lies on: the branches
	that did not go on fall now (FBFlowInstance>>decideDeferredChoiceWonBy:). Before the
	wait itself is taken out: the withdrawal settles the executors, and one that saw
	nothing pending and nothing suspended - the wait going on being in flight - would
	take itself for finished and close its scope under the resumed strand"
	token ifNotNil: [ flowInstance decideDeferredChoiceWonBy: token ].
	self takeTokenForSuspended: aSuspension satisfying: [ :each | aToken isNil or: [ each == aToken ] ].
	flowInstance dropWaitingEntriesMatching: aSuspension token: token.
	suspended remove: aSuspension.
	^ aSuspension resumeIn: self withToken: token value: aValue
]

{ #category : 'as yet unclassified' }
FBBaseExecutor >> resumeAfter: anExecutor [
	
	^ self
]

{ #category : 'finalization' }
FBBaseExecutor >> rootExecutor [
	^ suspendedExecutor 
		ifNotNil: [ suspendedExecutor rootExecutor ]
		ifNil: [ self ]
]

{ #category : 'executing' }
FBBaseExecutor >> scheduleStart [
	"the start pseudo-transition is queued through #addPending:withToken: like any other
	work, so #pending has a single writer. Its token is the first of the instance: it
	carries the root scope, and every token after it inherits that through
	FBBaseActivation>>childToken - until a sub flow call or an iteration opens a scope
	of its own. FBFlowInstance>>descendFrom: replaces this token for a sub flow child"

	self addPending: flowInstance start withToken: (FBToken new scope: flowInstance scope; yourself).
	flowInstance addEvent: FBFlowInstanceStarted new
]

{ #category : 'accessing' }
FBBaseExecutor >> stop [
	self popThenResume: [ ]
]

{ #category : 'as yet unclassified' }
FBBaseExecutor >> suspended [
	^ suspended 
]

{ #category : 'accessing' }
FBBaseExecutor >> suspendedExecutor [ 
	^ suspendedExecutor
]

{ #category : 'accessing' }
FBBaseExecutor >> suspendedExecutor: anObject [

	suspendedExecutor := anObject
]

{ #category : 'migrating' }
FBBaseExecutor >> normalizeQueues [
	"bring my queues from the shapes older stores wrote to the current one, and answer
	whether anything changed: a raw FBTransition in #pending (from before FBWorkItem,
	2026-09-03) becomes a work item without a token, and a single token under a
	suspension in #suspendedTokens (from before one suspension could hold several) becomes
	a queue of one. What FBFlowInstance>>normalizePersistedQueues asks of every executor
	for ApptiveGrid's database migration; nothing else reads the old shapes any more"
	| changed |
	changed := false.
	pending withIndexDo: [ :each :i |
		(each isKindOf: FBWorkItem) ifFalse: [
			pending at: i put: (FBWorkItem new transition: each; yourself).
			changed := true ] ].
	suspendedTokens ifNotNil: [
		suspendedTokens keys do: [ :key |
			| tokens |
			tokens := suspendedTokens at: key.
			(tokens isKindOf: Collection) ifFalse: [
				suspendedTokens at: key put: (OrderedCollection with: tokens).
				changed := true ] ] ].
	^ changed
]

{ #category : 'testing' }
FBBaseExecutor >> hasTokenIn: aScope [
	"is a token of aScope, or of a scope nested in it, still with me - queued on a work
	item or parked for a suspension? What FBFlowInstance>>isScopeLive: asks every active
	executor. A work item queued without a token (a rerun, a normalized old entry)
	belongs to no scope"
	(pending anySatisfy: [ :each | each token notNil and: [ aScope encloses: each token scope ] ]) ifTrue: [ ^ true ].
	suspendedTokens ifNil: [ ^ false ].
	^ suspendedTokens values anySatisfy: [ :tokens |
		tokens anySatisfy: [ :token | aScope encloses: token scope ] ]
]

{ #category : 'cancelling' }
FBBaseExecutor >> tokensSatisfying: aBlock [
	"the tokens in my bookkeeping aBlock accepts, queued or parked, left where they are -
	what #withdrawTokensSatisfying: would take"

	| found |
	found := OrderedCollection new.
	pending do: [ :each |
		(each token notNil and: [ aBlock value: each token ]) ifTrue: [ found add: each token ] ].
	suspendedTokens ifNotNil: [
		suspendedTokens values do: [ :tokens | found addAll: (tokens select: aBlock) ] ].
	^ found
]

{ #category : 'cancelling' }
FBBaseExecutor >> withdrawTokensSatisfying: aBlock [
	"take every strand whose token aBlock accepts out of my bookkeeping, and answer the
	tokens taken: work items off #pending, and tokens off the queues in #suspendedTokens
	- a suspension whose last token went falls out of #suspended with it, once per
	token taken, since #suspended holds the same object once per parked strand. A
	suspension that recorded no token (parked before tokens were kept), and a work item
	queued without one, are never touched. The one place the queues are emptied from
	outside a step; FBFlowInstance>>withdrawStrandsSatisfying: asks it of every active
	executor and settles me afterwards"

	| taken |
	taken := OrderedCollection new.
	(pending select: [ :each | each token notNil and: [ aBlock value: each token ] ]) do: [ :item |
		pending remove: item.
		taken add: item token ].
	suspendedTokens ifNil: [ ^ taken ].
	suspendedTokens keys do: [ :suspension |
		| queue |
		queue := suspendedTokens at: suspension.
		(queue select: aBlock) do: [ :token |
			queue remove: token.
			suspended remove: suspension ifAbsent: [ ].
			suspension strandWithdrawn: token.
			taken add: token ].
		queue ifEmpty: [ suspendedTokens removeKey: suspension ] ].
	^ taken
]

{ #category : 'cancelling' }
FBBaseExecutor >> settleAfterWithdrawal [
	"strands were taken out of my queues from outside a step (#withdrawTokensSatisfying:).
	Whoever, like a parallel scope, would have moved on at the end of the step that
	emptied its queue has to move on now, or nothing ever will - the runner sees
	nothing pending and stops. Nothing to do for a plain executor: with nothing pending
	and nothing suspended it is at its end, and the instance notices"
]
