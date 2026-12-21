"
A stand-in for a foreign proxy, such as Soil's SoilObjectProxy, in tests that need no Soil.

It is a ProtoObject, so it is not an Object: `class includesBehavior: Object` is false, and `class` answers the proxy class, not the target's. It answers `==`, `class` and `isNil` itself (isNil is forwarded, like Soil's proxy does) and forwards every other message to its target, among them `=`, `hash`, `printString` and `yourself` (ProtoObject has none of these). It does not answer `isIdenticalTo:`; that is what FBTestIdentityProxy adds.

Create it with #on:, never with a cascade ending in `yourself`: `yourself` is forwarded and answers the target, not the proxy. Two proxies on the same target are two objects, as with Soil proxies, which are created anew on every load.
"
Class {
	#name : 'FBTestForwardingProxy',
	#superclass : 'ProtoObject',
	#instVars : [
		'target'
	],
	#category : 'FluxBase-Core-Tests-Support',
	#package : 'FluxBase-Core-Tests',
	#tag : 'Support'
}

{ #category : 'instance creation' }
FBTestForwardingProxy class >> on: aTarget [

	^ self basicNew setTarget: aTarget
]

{ #category : 'reflective operations' }
FBTestForwardingProxy >> doesNotUnderstand: aMessage [

	^ aMessage sendTo: target
]

{ #category : 'testing' }
FBTestForwardingProxy >> isNil [

	^ target isNil
]

{ #category : 'initialization' }
FBTestForwardingProxy >> setTarget: aTarget [

	target := aTarget
]

{ #category : 'accessing' }
FBTestForwardingProxy >> target [

	^ target
]
