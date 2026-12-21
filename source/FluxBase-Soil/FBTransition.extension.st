Extension { #name : 'FBTransition' }

{ #category : '*FluxBase-Soil' }
FBTransition class >> isSoilClusterRoot [

	"Soil reads this on the class of an object it writes. Answering true makes every
	transition -- and every subclass of FBTransition -- a cluster of its own that is shared by
	reference, instead of a copy inside the cluster of whatever points to it."
	^ true
]
