"
A workflow is the long-lived object around flows that change over time. It holds exactly one editable flow, the draft (the same object over all versions), and the current version, an FBFlowVersion, which holds a copy of the graph of the draft as a flow of the class of the draft. Older versions are reached from the current one through #previous; nothing else lists them, so that loading a workflow does not get slower with every version.

New instances run on the current version (#newInstance), instances started before stay on theirs, and a test instance runs on the draft (#newTestInstance). Whoever changes the draft tells me with #draftChanged.

Subclasses may keep the draft somewhere else by overriding #draft and #draft:, so I reach it through these two only. Objects that were stored before their class became a subclass of mine come back with all my instance variables nil and were never initialized: reading tolerates nil and does not write.
"
Class {
	#name : 'FBWorkflow',
	#superclass : 'Object',
	#instVars : [
		'draft',
		'currentVersion',
		'hasUnversionedChanges'
	],
	#category : 'FluxBase-Core-Model',
	#package : 'FluxBase-Core',
	#tag : 'Model'
}

{ #category : 'versioning' }
FBWorkflow >> createVersion [
	"Answer a new version with a copy of the graph of my draft and make it my current one. The graph of the draft is not changed, except that a draft without a start node gets one."

	| flow version |
	"A flow makes its start node when it is first read, and a version may not be written. So the draft makes it now and the copy has one"
	self draft start.
	flow := self draft copyGraph.
	flow workflow: self.
	version := FBFlowVersion new.
	version
		number: (currentVersion ifNil: [ 1 ] ifNotNil: [ :former | former number + 1 ]);
		createdAt: DateAndTime now;
		previous: currentVersion;
		flow: flow.
	currentVersion := version.
	hasUnversionedChanges := false.
	^ version
]

{ #category : 'testing' }
FBWorkflow >> createsVersionOnDemand [
	"whether #newInstance makes a version by itself when the draft has changes that are in none. A method and not stored state, subclasses override it"

	^ false
]

{ #category : 'accessing' }
FBWorkflow >> currentVersion [
	"the FBFlowVersion whose flow new instances run on, or nil as long as there is none"

	^ currentVersion
]

{ #category : 'versioning' }
FBWorkflow >> discardDraft [
	"Reset my draft to the current version. The draft stays the same object and gets a new copy of the graph of the version. Without a version there is nothing to go back to."

	| version |
	version := self currentVersion ifNil: [
		           FBWorkflowWithoutVersion signal: 'a draft cannot be discarded as long as there is no version' ].
	self draft removeAllNodes.
	version flow copyGraphInto: self draft.
	hasUnversionedChanges := false.
	self discardTestInstance
]

{ #category : 'testing' }
FBWorkflow >> discardTestInstance [
	"The draft changed, so an instance that tests it is out of date. Nothing to do here: how test instances are kept, one or several, is not decided yet and is up to the application, which overrides this"
]

{ #category : 'accessing' }
FBWorkflow >> draft [
	"the one flow of mine that is edited"

	^ draft
]

{ #category : 'accessing' }
FBWorkflow >> draft: aFlow [
	draft := aFlow.
	aFlow workflow: self
]

{ #category : 'versioning' }
FBWorkflow >> draftChanged [
	"to be sent after every change of the draft"

	hasUnversionedChanges := true.
	self discardTestInstance
]

{ #category : 'testing' }
FBWorkflow >> hasUnversionedChanges [
	"whether my draft has changes that are in no version"

	^ self currentVersion isNil or: [ hasUnversionedChanges == true ]
]

{ #category : 'initialization' }
FBWorkflow >> initialize [
	super initialize.
	self draft: self newDraft
]

{ #category : 'initialization' }
FBWorkflow >> newDraft [
	^ FBFlow new
]

{ #category : 'instance creation' }
FBWorkflow >> newInstance [
	"Answer an instance of my current version"

	(self createsVersionOnDemand and: [ self hasUnversionedChanges ])
		ifTrue: [ self createVersion ].
	self currentVersion ifNil: [
		FBWorkflowWithoutVersion signal: 'there is no version to create an instance of' ].
	^ self currentVersion flow newInstance
]

{ #category : 'instance creation' }
FBWorkflow >> newSubFlowInstance [
	"Answer the instance a sub flow call runs, on my current version. That version is checked at each call and not when FBSubFlowNode>>subFlow: gets me, as it changes with every version"

	| instance |
	instance := self newInstance.
	instance flow validateAsSubFlow.
	^ instance
]

{ #category : 'instance creation' }
FBWorkflow >> newTestInstance [
	"an instance of my draft"

	^ self draft newInstance
]

{ #category : 'validating' }
FBWorkflow >> validateAsSubFlow [
	"Nothing to check when a sub flow node is given me, see #newSubFlowInstance"
]
