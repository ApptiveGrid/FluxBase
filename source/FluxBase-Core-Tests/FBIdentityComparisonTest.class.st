"
Documents how FBNode, FBTransition, FBFlow and FBFlowVersion compare: by identity, and proxy-proof. A stand-in for the real object (a Soil proxy, here FBTestForwardingProxy and FBTestIdentityProxy) is equal to the object it stands for, in all four cases (object/object, proxy/object, object/proxy, proxy/proxy), for #isIdenticalTo: and for #=. Two different objects stay different, even with the same id. Without a proxy everything is identity.

#hash is not overridden: it stays the identity hash, and a proxy forwards it, so a Set, a Dictionary and an OrderedCollection find the object by its proxy and the other way round. What cannot work are the identity collections and #==: a proxy answers #identityHash and #== itself, so IdentitySet, IdentityDictionary and #identityIncludes: do not find it.

These tests need nothing from apptive-common: both proxies and the four classes answer #isIdenticalTo: themselves.
"
Class {
	#name : 'FBIdentityComparisonTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'private' }
FBIdentityComparisonTest >> casesDo: aBlock [

	"Evaluate aBlock with two different objects of each of the four classes and each of the two proxy classes."
	{ 
		[ FBNode new ].
		[ FBTransition new ].
		[ FBFlow new ].
		[ FBFlowVersion new ] } do: [ :builder | 
		{ 
			FBTestForwardingProxy.
			FBTestIdentityProxy } do: [ :proxyClass | 
			aBlock value: builder value value: builder value value: proxyClass ] ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testArrayKeysFindProxiesInBothDirections [

	self casesDo: [ :first :second :proxyClass | 
		| dictionary |
		dictionary := Dictionary new.
		dictionary at: { 
				first.
				1 } put: #found.
		self
			assert: (dictionary at: { 
						 (proxyClass on: first).
						 1 } ifAbsent: [ nil ])
			equals: #found.
		self
			assert: (dictionary at: { 
						 (proxyClass on: second).
						 1 } ifAbsent: [ #absent ])
			equals: #absent.
		dictionary := Dictionary new.
		dictionary at: { 
				(proxyClass on: first).
				1 } put: #found.
		self
			assert: (dictionary at: { 
						 first.
						 1 } ifAbsent: [ nil ])
			equals: #found.
		self assert: dictionary size equals: 1 ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testDictionaryFindsProxyInBothDirections [

	self casesDo: [ :first :second :proxyClass | 
		| dictionary |
		dictionary := Dictionary new.
		dictionary at: first put: #first.
		self assert: (dictionary at: (proxyClass on: first) ifAbsent: [ nil ]) equals: #first.
		self assert: (dictionary at: (proxyClass on: second) ifAbsent: [ #absent ]) equals: #absent.
		self assert: (dictionary includesKey: (proxyClass on: first)).
		"a proxy as key replaces the entry of the object it stands for"
		dictionary at: (proxyClass on: first) put: #again.
		self assert: dictionary size equals: 1.
		self assert: (dictionary at: first) equals: #again.
		"and the other way round"
		dictionary := Dictionary new.
		dictionary at: (proxyClass on: first) put: #first.
		self assert: (dictionary at: first ifAbsent: [ nil ]) equals: #first.
		self assert: (dictionary at: second ifAbsent: [ #absent ]) equals: #absent.
		self assert: (dictionary at: (proxyClass on: first) ifAbsent: [ nil ]) equals: #first.
		dictionary removeKey: first.
		self assert: dictionary isEmpty ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testHashStaysIdentityHash [

	self casesDo: [ :first :second :proxyClass | 
		| proxy |
		proxy := proxyClass on: first.
		self assert: first hash equals: first identityHash.
		self assert: proxy hash equals: first hash.
		self assert: (proxyClass on: first) hash equals: proxy hash ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testIdentityCollectionsDoNotFindProxies [

	"Not supported: a proxy answers #== and #identityHash itself, so identity collections and #identityIncludes: do not find the object by its proxy. Collections that are to hold proxies have to compare with #= (or #isIdenticalTo:). The other direction (a proxy as element, the object as argument) is left out: whether it finds anything depends on how the collection scans, and IdentitySet forwards #enclosedElement to the target."
	self casesDo: [ :first :second :proxyClass | 
		| proxy set dictionary |
		proxy := proxyClass on: first.
		set := IdentitySet with: first.
		self assert: (set includes: first).
		self deny: (set includes: proxy).
		dictionary := IdentityDictionary new.
		dictionary at: first put: #first.
		self assert: (dictionary at: proxy ifAbsent: [ #absent ]) equals: #absent.
		self deny: ({ first } identityIncludes: proxy).
		self deny: first == proxy.
		self deny: proxy == first ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testNilNumberAndStringAreNeverEqual [

	self casesDo: [ :first :second :proxyClass | 
		| label |
		label := first class name , '/' , proxyClass name.
		{ nil. 3. 'abc'. #abc. Object new } do: [ :other | 
			self deny: (first isIdenticalTo: other) description: label.
			self deny: first = other description: label.
			self deny: ((proxyClass on: first) isIdenticalTo: other) description: label.
			self deny: (proxyClass on: first) = other description: label ].
		self deny: first = (proxyClass on: second) description: label ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testObjectComparedWithObjectIsIdentity [

	| first second |
	self casesDo: [ :a :b :proxyClass | 
		| label |
		label := a class name , '/' , proxyClass name.
		self assert: (a isIdenticalTo: a) description: label.
		self assert: a = a description: label.
		self deny: (a isIdenticalTo: b) description: label.
		self deny: a = b description: label.
		self deny: b = a description: label ].
	"two nodes with the same id are two nodes, of the same class or not"
	first := FBNode new setId: 'same'.
	second := FBNode new setId: 'same'.
	self deny: first = second.
	self deny: (first isIdenticalTo: second).
	self deny: first = (FBTestTask new setId: 'same').
	"and so are two transitions"
	first := FBTransition new.
	second := FBTransition new.
	first instVarNamed: 'id' put: 'same'.
	second instVarNamed: 'id' put: 'same'.
	self deny: first = second.
	self deny: (first isIdenticalTo: second)
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testOrderedCollectionFindsAndRemovesProxy [

	self casesDo: [ :first :second :proxyClass | 
		| collection |
		collection := OrderedCollection with: first.
		self assert: (collection includes: (proxyClass on: first)).
		self deny: (collection includes: (proxyClass on: second)).
		self assert: (collection indexOf: (proxyClass on: first)) equals: 1.
		self should: [ collection remove: (proxyClass on: second) ] raise: NotFound.
		self assert: collection size equals: 1.
		collection remove: (proxyClass on: first).
		self assert: collection isEmpty.
		collection := OrderedCollection with: (proxyClass on: first).
		self assert: (collection includes: first).
		self deny: (collection includes: second).
		self assert: (collection indexOf: first) equals: 1.
		collection remove: first.
		self assert: collection isEmpty ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testProxyOfOtherTargetIsNeverEqual [

	self casesDo: [ :first :second :proxyClass | 
		| label proxyOfSecond |
		label := first class name , '/' , proxyClass name.
		proxyOfSecond := proxyClass on: second.
		self deny: (first isIdenticalTo: proxyOfSecond) description: label.
		self deny: first = proxyOfSecond description: label.
		self deny: (proxyOfSecond isIdenticalTo: first) description: label.
		self deny: proxyOfSecond = first description: label.
		self deny: ((proxyClass on: first) isIdenticalTo: proxyOfSecond) description: label.
		self deny: (proxyClass on: first) = proxyOfSecond description: label.
		self deny: (proxyOfSecond isIdenticalTo: (proxyClass on: first)) description: label ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testProxyOfSameTargetIsEqualInAllFourCases [

	self casesDo: [ :first :second :proxyClass | 
		| label proxy |
		label := first class name , '/' , proxyClass name.
		proxy := proxyClass on: first.
		"object / proxy"
		self assert: (first isIdenticalTo: proxy) description: label.
		self assert: first = proxy description: label.
		"proxy / object"
		self assert: (proxy isIdenticalTo: first) description: label.
		self assert: proxy = first description: label.
		"proxy / proxy, two proxies on the same target are two objects"
		self deny: proxy == (proxyClass on: first).
		self assert: (proxy isIdenticalTo: (proxyClass on: first)) description: label.
		self assert: proxy = (proxyClass on: first) description: label.
		"a proxy is equal to itself"
		self assert: (proxy isIdenticalTo: proxy) description: label.
		self assert: proxy = proxy description: label.
		"and a proxy of another kind of proxy"
		self
			assert: (first isIdenticalTo: (FBTestForwardingProxy on: first))
			description: label.
		self
			assert: (first isIdenticalTo: (FBTestIdentityProxy on: first))
			description: label.
		self
			assert: ((FBTestForwardingProxy on: first) isIdenticalTo: (FBTestIdentityProxy on: first))
			description: label.
		"not supported: an identity proxy does not look through a forwarding proxy"
		self
			deny: ((FBTestIdentityProxy on: first) isIdenticalTo: (FBTestForwardingProxy on: first))
			description: label ]
]

{ #category : 'tests' }
FBIdentityComparisonTest >> testSetFindsProxyInBothDirections [

	self casesDo: [ :first :second :proxyClass | 
		| set |
		set := Set with: first.
		self assert: (set includes: (proxyClass on: first)).
		self deny: (set includes: (proxyClass on: second)).
		"adding the proxy of an element adds nothing"
		set add: (proxyClass on: first).
		self assert: set size equals: 1.
		set add: second.
		self assert: set size equals: 2.
		set remove: (proxyClass on: second).
		self assert: set size equals: 1.
		set := Set with: (proxyClass on: first).
		self assert: (set includes: first).
		self deny: (set includes: second).
		self assert: (set includes: (proxyClass on: first)).
		set add: first.
		self assert: set size equals: 1 ]
]
