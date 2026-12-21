Class {
	#name : 'BaselineOfFluxBase',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfFluxBase',
	#package : 'BaselineOfFluxBase'
}

{ #category : 'baselines' }
BaselineOfFluxBase >> baseline: spec [
	<baseline>
	spec for: #'common' do: [
		self soil: spec.
		spec 
			package: 'FluxBase-Core' with: [ 
				spec requires: #() ];
			package: 'FluxBase-Core-Tests' with: [ 
				spec requires: #('FluxBase-Core') ];
			package: 'FluxBase-Roassal' with: [
				spec requires: #('FluxBase-Core') ];
			package: 'FluxBase-Soil' with: [
				spec requires: #('FluxBase-Core') ];
			package: 'FluxBase-Soil-Tests' with: [
				spec requires: #('FluxBase-Core-Tests' 'FluxBase-Soil' 'Soil') ].
			
		spec 
			group: 'Core' with: #('FluxBase-Core' 'FluxBase-Core-Tests');
			group: 'Dev' with: #( 'Core' 'FluxBase-Roassal' );
			group: 'soil' with: #( 'FluxBase-Core' 'FluxBase-Soil' 'FluxBase-Soil-Tests' );
			group: 'default' with: #( 'Dev' ) ]
]

{ #category : 'baselines' }
BaselineOfFluxBase >> soil: spec [

	"The same Soil commit as BaselineOfApptiveCommon>>soil:, so that every image that
	loads both names one Soil. Soil-Core is the part of Soil that FluxBase needs, without
	tests (Soil's default group includes them). Only FluxBase-Soil-Tests requires the
	project, so it is loaded only with the group soil, the CI run for FluxBase-Soil.
	The group is called soil, in lower case: a group and a project share one namespace
	in a baseline and names are compared case-sensitively, so Soil is the project and
	soil the group."

	spec baseline: 'Soil' with: [
		spec
			repository: 'github://ApptiveGrid/Soil:f0bb0c2302c5d6ae7884bc91ad72142d732d0361/src';
			loads: #('Soil-Core') ]
]
