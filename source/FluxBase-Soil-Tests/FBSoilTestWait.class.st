"
A wait that never finds its condition holding and can be resumed from outside, so a flow parks on it and a test resumes it through #resumeWaitingAt:with: or #signal:with:. The stored wait nodes FBPluggableWait and FBExternalWait carry a condition block, and Soil cannot store a block; this one answers its condition from a method, so a flow that waits on it can be written to a Soil database.

Inherits FBWaitForCondition's #isAbstract, so it stays out of the exposed node set that FBMergeGatewayTest>>testAllExposedNodeClassesHaveATypeName walks - a test stand-in, not a node type users can pick.
"
Class {
	#name : 'FBSoilTestWait',
	#superclass : 'FBWaitForCondition',
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'evaluating' }
FBSoilTestWait >> evaluateConditionWith: anObject [

	^ false
]

{ #category : 'testing' }
FBSoilTestWait >> isExternallyResumable [

	^ true
]
