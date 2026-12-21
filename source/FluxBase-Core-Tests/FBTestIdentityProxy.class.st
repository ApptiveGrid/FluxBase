"
A stand-in for Soil's SoilObjectProxy: a FBTestForwardingProxy that also answers #isIdenticalTo: itself, over its target. Another proxy of this kind is identical if it has the same target; anything else is identical if it is the target. Like Soil's proxy it does not forward the question, so nothing about the other side is asked of the target.
"
Class {
	#name : 'FBTestIdentityProxy',
	#superclass : 'FBTestForwardingProxy',
	#category : 'FluxBase-Core-Tests-Support',
	#package : 'FluxBase-Core-Tests',
	#tag : 'Support'
}

{ #category : 'testing' }
FBTestIdentityProxy >> isIdenticalTo: anObject [

	(anObject class includesBehavior: FBTestIdentityProxy) ifTrue: [ 
		^ target == anObject target ].
	^ target == anObject
]
