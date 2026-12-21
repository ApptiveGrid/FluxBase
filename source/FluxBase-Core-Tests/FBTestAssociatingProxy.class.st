"
A FBTestIdentityProxy that answers #-> itself, so that an association built from it keeps the proxy as its key. The other two proxies forward #->, and the association then holds the target: a walk that puts the nodes it meets into associations never sees a proxy, which hides whether it copes with one. This proxy stands for one that does not unwrap there.
"
Class {
	#name : 'FBTestAssociatingProxy',
	#superclass : 'FBTestIdentityProxy',
	#category : 'FluxBase-Core-Tests-Support',
	#package : 'FluxBase-Core-Tests',
	#tag : 'Support'
}

{ #category : 'converting' }
FBTestAssociatingProxy >> -> anObject [

	^ Association key: self value: anObject
]
