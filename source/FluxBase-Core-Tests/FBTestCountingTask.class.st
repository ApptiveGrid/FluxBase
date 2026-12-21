"
A task that counts how often it is asked for its #outgoing, which is what a walk over the graph does once per node it visits. Lets a test tell a node that was visited once from one that was visited again because the walk did not recognize it behind a proxy.

Keeps FBPluggableTask's #isAbstract, so it stays out of the exposed node set that FBMergeGatewayTest>>testAllExposedNodeClassesHaveATypeName walks.
"
Class {
	#name : 'FBTestCountingTask',
	#superclass : 'FBPluggableTask',
	#instVars : [
		'outgoingAsked'
	],
	#category : 'FluxBase-Core-Tests-Support',
	#package : 'FluxBase-Core-Tests',
	#tag : 'Support'
}

{ #category : 'accessing' }
FBTestCountingTask >> outgoing [

	outgoingAsked := self outgoingAsked + 1.
	^ super outgoing
]

{ #category : 'accessing' }
FBTestCountingTask >> outgoingAsked [

	^ outgoingAsked ifNil: [ 0 ]
]

{ #category : 'accessing' }
FBTestCountingTask >> resetOutgoingAsked [

	outgoingAsked := 0
]
