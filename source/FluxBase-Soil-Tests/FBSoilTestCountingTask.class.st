"
A task that counts how often it is asked for its #outgoing, which is what a walk over the graph does once per node it visits. Lets a test tell a node that was visited once from one that was visited again because the walk did not recognize it behind a proxy.

Counts in an instance variable and not in a block, unlike FBTestCountingTask, so that it can be written to a Soil database. Answers #isAbstract true, so it stays out of the exposed node set that FBMergeGatewayTest>>testAllExposedNodeClassesHaveATypeName walks - a test stand-in, not a node type users can pick.
"
Class {
	#name : 'FBSoilTestCountingTask',
	#superclass : 'FBTask',
	#instVars : [
		'outgoingAsked'
	],
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'testing' }
FBSoilTestCountingTask class >> isAbstract [

	^ true
]

{ #category : 'accessing' }
FBSoilTestCountingTask >> outgoing [

	outgoingAsked := self outgoingAsked + 1.
	^ super outgoing
]

{ #category : 'accessing' }
FBSoilTestCountingTask >> outgoingAsked [

	^ outgoingAsked ifNil: [ 0 ]
]

{ #category : 'accessing' }
FBSoilTestCountingTask >> resetOutgoingAsked [

	outgoingAsked := 0
]
