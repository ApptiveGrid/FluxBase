"
What comparing a node, a transition and a flow gives when one side is the Soil proxy of the other, and what a proxy does to the collections that hold them. Documents the behaviour of the Soil commit that FluxBase names, measured here: SoilObjectProxy>>isIdenticalTo: answers false for a proxy that is not loaded and a real object as argument, and compares the object ids of two proxies without loading them.

A transaction answers one object per object id. A proxy asks its transaction whether it has the object (SoilObjectProxy>>objectIsNotLoaded), so once the object is loaded in the transaction every proxy of it in that transaction counts as loaded. A loaded node against a proxy of the same node that is not loaded cannot arise in one transaction, and the first test shows it. It does arise across transactions, where the two are different objects with one id; the third test documents what the comparison says then.
"
Class {
	#name : 'FBSoilProxyTest',
	#superclass : 'FBSoilTestCase',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'private' }
FBSoilProxyTest >> flowWithAWait [
	"start -> wait -> after -> end"

	| start wait |
	start := FBStartEvent new.
	wait := start addOutgoingNode: (FBSoilTestWait named: 'wait').
	(wait addOutgoingNode: (FBTask named: 'after')) addOutgoingNode: FBEndEvent new.
	^ FBFlow new start: start
]

{ #category : 'private' }
FBSoilProxyTest >> isLoaded: anObjectId [
	"does the current transaction hold the object with this id, without reading it"

	^ (transaction objectAt: anObjectId ifAbsent: [ nil ]) notNil
]

{ #category : 'private' }
FBSoilProxyTest >> storeAFlow [
	"write a flow to the database and begin the transaction that follows, in which nothing is loaded. Answers the object ids of a node, of another node, of a transition and of the flow, so that no test has to load a node to learn which one it is"

	| flow wait ids |
	self store: self flowWithAWait at: #flow.
	transaction commit.
	"the ids are read in a transaction of their own, which loads what it likes and is thrown away"
	transaction := soil newTransaction.
	flow := self fetch: #flow.
	wait := self nodeNamed: 'wait' in: flow.
	ids := Dictionary new.
	ids
		at: #wait put: (transaction objectIdOf: wait);
		at: #after put: (transaction objectIdOf: (self nodeNamed: 'after' in: flow));
		at: #transition put: (transaction objectIdOf: wait incoming first);
		at: #flow put: (transaction objectIdOf: flow).
	transaction abort.
	transaction := soil newTransaction.
	^ ids
]

{ #category : 'tests' }
FBSoilProxyTest >> testALoadedNodeAndTheProxyOfItInOneTransactionAreIdentical [
	"the proxy is made while nothing is loaded, then the object is. The proxy then counts as loaded, because its transaction has the object, and the comparison finds the object behind it, in both directions and for =, for a node, a transition and a flow"

	| ids |
	ids := self storeAFlow.

	ids do: [ :id | | proxy real |
		proxy := transaction proxyForObjectId: id.
		self assert: proxy objectIsNotLoaded.
		real := proxy soilRealObject.
		self deny: proxy objectIsNotLoaded.
		self assert: (real isIdenticalTo: proxy).
		self assert: (proxy isIdenticalTo: real).
		self assert: real = proxy.
		self assert: proxy = real.
		self assert: (real isIdenticalTo: (transaction proxyForObjectId: id)) ]
]

{ #category : 'tests' }
FBSoilProxyTest >> testANodeOfAnEarlierTransactionIsNotIdenticalToTheProxyOfItsIdInALaterOne [
	"documents what the comparison says across transactions: two objects with one object id, so not identical, and the proxy that is not loaded stays so. What the later transaction answers is the answer of Soil for a proxy that is not loaded and a real object as argument. An instance that is kept in a variable over a commitAndReload would meet this"

	| ids old proxy |
	ids := self storeAFlow.
	old := (transaction proxyForObjectId: (ids at: #wait)) soilRealObject.
	self commitAndReload.

	proxy := transaction proxyForObjectId: (ids at: #wait).
	self assert: proxy objectIsNotLoaded.
	self deny: (old isIdenticalTo: proxy).
	self deny: (proxy isIdenticalTo: old).
	self assert: proxy objectIsNotLoaded.
	self deny: old = proxy.
	self deny: proxy = old
]

{ #category : 'tests' }
FBSoilProxyTest >> testAProxyOfAnotherNodeIsNotIdenticalAndIsNotLoadedByTheComparison [

	| ids wait proxy |
	ids := self storeAFlow.
	wait := (transaction proxyForObjectId: (ids at: #wait)) soilRealObject.
	proxy := transaction proxyForObjectId: (ids at: #after).

	self deny: (wait isIdenticalTo: proxy).
	self deny: (proxy isIdenticalTo: wait).
	self assert: proxy objectIsNotLoaded.
	self deny: (self isLoaded: (ids at: #after))
]

{ #category : 'tests' }
FBSoilProxyTest >> testSetAndDictionaryFindANodeThroughItsProxy [
	"the proxy forwards #hash, which loads its node, and the Set or Dictionary compares with = after that: a node and any proxy of it find each other in both directions"

	| id real set dictionary |
	id := (self storeAFlow) at: #wait.
	set := Set new.
	set add: (transaction proxyForObjectId: id).
	real := (transaction proxyForObjectId: id) soilRealObject.

	self assert: (set includes: real).
	self assert: (set includes: (transaction proxyForObjectId: id)).
	set := Set with: real.
	self assert: (set includes: (transaction proxyForObjectId: id)).
	dictionary := Dictionary new.
	dictionary at: real put: #found.
	self assert: (dictionary at: (transaction proxyForObjectId: id) ifAbsent: [ nil ]) equals: #found.
	dictionary := Dictionary new.
	dictionary at: (transaction proxyForObjectId: id) put: #found.
	self assert: (dictionary at: real ifAbsent: [ nil ]) equals: #found
]

{ #category : 'tests' }
FBSoilProxyTest >> testTwoProxiesOfOneNodeAreIdenticalWithoutLoadingAnything [
	"isIdenticalTo: compares the object ids of two proxies and reads nothing; = is forwarded to the node of the receiver, which loads that one and only that one"

	| ids first second different |
	ids := self storeAFlow.
	first := transaction proxyForObjectId: (ids at: #wait).
	second := transaction proxyForObjectId: (ids at: #wait).
	different := transaction proxyForObjectId: (ids at: #after).

	self assert: (first isIdenticalTo: second).
	self deny: (first isIdenticalTo: different).
	self deny: (self isLoaded: (ids at: #wait)).
	self deny: (self isLoaded: (ids at: #after)).

	self assert: first = second.
	self assert: (self isLoaded: (ids at: #wait)).
	self deny: (self isLoaded: (ids at: #after)).
	self deny: first = different
]
