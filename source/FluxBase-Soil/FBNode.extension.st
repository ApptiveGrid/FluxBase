Extension { #name : 'FBNode' }

{ #category : '*FluxBase-Soil' }
FBNode class >> isSoilClusterRoot [

	"Soil reads this on the class of an object it writes. Answering true makes every
	node -- and every subclass of FBNode -- a cluster of its own that is shared by
	reference, instead of a copy inside the cluster of whatever points to it."
	^ true
]
