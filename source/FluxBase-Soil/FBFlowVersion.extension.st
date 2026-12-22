Extension { #name : 'FBFlowVersion' }

{ #category : '*FluxBase-Soil' }
FBFlowVersion class >> isSoilClusterRoot [

	"Soil reads this on the class of an object it writes. Answering true gives every
	version a record of its own: the workflow refers to the current version and each
	version to its predecessor, so without one the whole history would be embedded
	in the record of the workflow."
	^ true
]
