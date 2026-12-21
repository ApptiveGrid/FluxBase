"
Documents how FBTestForwardingProxy and FBTestIdentityProxy behave, as the later steps of the Soil work build on it: a proxy is no Object, answers == and class itself, forwards = and hash with the argument unchanged, and only the identity proxy answers #isIdenticalTo: itself.
"
Class {
	#name : 'FBTestProxyTest',
	#superclass : 'FBTest',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'tests' }
FBTestProxyTest >> testClassAnswersProxyClass [

	| target |
	target := Object new.
	self assert: (FBTestForwardingProxy on: target) class equals: FBTestForwardingProxy.
	self assert: (FBTestIdentityProxy on: target) class equals: FBTestIdentityProxy
]

{ #category : 'tests' }
FBTestProxyTest >> testEqualityIsForwardedWithUnchangedArgument [

	"Documents today's behaviour: = is forwarded to the target with the argument as given, so it is not proxy-proof in the direction target = proxy."
	| target proxy |
	target := Object new.
	proxy := FBTestForwardingProxy on: target.
	self assert: (proxy = target).
	self deny: (target = proxy).
	self deny: (proxy = (FBTestForwardingProxy on: target))
]

{ #category : 'tests' }
FBTestProxyTest >> testForwardingProxyForwardsIsIdenticalTo [

	| target proxy |
	(Object canUnderstand: #isIdenticalTo:) ifFalse: [ ^ self skip ].
	target := Object new.
	proxy := FBTestForwardingProxy on: target.
	self assert: (proxy isIdenticalTo: target).
	self deny: (proxy isIdenticalTo: Object new)
]

{ #category : 'tests' }
FBTestProxyTest >> testForwardsMessagesToTarget [

	| proxy |
	proxy := FBTestForwardingProxy on: 'abc' copy.
	self assert: proxy size equals: 3.
	self assert: proxy asUppercase equals: 'ABC'.
	self assert: proxy hash equals: proxy target hash
]

{ #category : 'tests' }
FBTestProxyTest >> testIdentityProxyAnswersIsIdenticalToItself [

	| target proxy |
	target := Object new.
	proxy := FBTestIdentityProxy on: target.
	self assert: (proxy isIdenticalTo: target).
	self assert: (proxy isIdenticalTo: (FBTestIdentityProxy on: target)).
	self deny: (proxy isIdenticalTo: Object new).
	self deny: (proxy isIdenticalTo: (FBTestIdentityProxy on: Object new)).
	self deny: (proxy isIdenticalTo: nil)
]

{ #category : 'tests' }
FBTestProxyTest >> testIsNilIsForwarded [

	self assert: (FBTestForwardingProxy on: nil) isNil.
	self deny: (FBTestForwardingProxy on: Object new) isNil
]

{ #category : 'tests' }
FBTestProxyTest >> testNewProxiesAreDistinctObjects [

	| target first second |
	target := Object new.
	first := FBTestForwardingProxy on: target.
	second := FBTestForwardingProxy on: target.
	self deny: first == second.
	self assert: first == first.
	self deny: (first == target)
]

{ #category : 'tests' }
FBTestProxyTest >> testPrintStringIsForwarded [

	self assert: (FBTestForwardingProxy on: 42) printString equals: '42'
]

{ #category : 'tests' }
FBTestProxyTest >> testProxyIsNotAnObject [

	| target |
	target := Object new.
	self deny: ((FBTestForwardingProxy on: target) class includesBehavior: Object).
	self deny: ((FBTestIdentityProxy on: target) class includesBehavior: Object).
	self assert: (target class includesBehavior: Object)
]

{ #category : 'tests' }
FBTestProxyTest >> testYourselfAnswersTarget [

	| target |
	target := Object new.
	self assert: (FBTestForwardingProxy on: target) yourself == target.
	self assert: (FBTestIdentityProxy on: target) yourself == target
]
