"
A task that owns the value of its property #owned: a copy of the node gets a copy of that value and shares all the others. Stands in for a node class of an application that overrides FBNode>>copyOfPropertyValue:at:.

Answers #isAbstract true, so it stays out of the exposed node set that FBMergeGatewayTest>>testAllExposedNodeClassesHaveATypeName walks - a test stand-in, not a node type users can pick.
"
Class {
	#name : 'FBTestValueCopyingTask',
	#superclass : 'FBTask',
	#category : 'FluxBase-Core-Tests',
	#package : 'FluxBase-Core-Tests'
}

{ #category : 'testing' }
FBTestValueCopyingTask class >> isAbstract [

	^ true
]

{ #category : 'copying' }
FBTestValueCopyingTask >> copyOfPropertyValue: aValue at: aKey [

	aKey = #owned ifTrue: [ ^ aValue copy ].
	^ super copyOfPropertyValue: aValue at: aKey
]
