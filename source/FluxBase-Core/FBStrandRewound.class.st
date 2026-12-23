"
I record that a strand of execution was rewound: FBFlowInstance>>rewindTo: took the token I name and everything descending from it back, forgot the activations on them and queued the step again on a fresh token. The events of the forgotten activations stay in the log before me.

	tokenId	the token of the activation rewound to, by id
"
Class {
	#name : 'FBStrandRewound',
	#superclass : 'FBFlowInstanceEvent',
	#instVars : [
		'tokenId'
	],
	#category : 'FluxBase-Core-Event',
	#package : 'FluxBase-Core',
	#tag : 'Event'
}

{ #category : 'printing' }
FBStrandRewound >> message [
	^ 'strand rewound: ', tokenId asString
]

{ #category : 'printing' }
FBStrandRewound >> printOn: aStream [
	super printOn: aStream.
	aStream << 'strand rewound ' << tokenId asString
]

{ #category : 'accessing' }
FBStrandRewound >> token: aToken [
	tokenId := aToken id
]

{ #category : 'accessing' }
FBStrandRewound >> tokenId [
	^ tokenId
]

{ #category : 'accessing' }
FBStrandRewound >> type [
	^ #strandRewound
]
