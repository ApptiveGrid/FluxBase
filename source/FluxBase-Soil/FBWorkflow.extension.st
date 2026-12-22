Extension { #name : 'FBWorkflow' }

{ #category : '*FluxBase-Soil' }
FBWorkflow class >> isSoilClusterRoot [

	"Soil reads this on the class of an object it writes. Answering true gives every
	workflow a record of its own: the draft and the versions refer back to the
	workflow, and without one each of them would embed a copy."
	^ true
]
