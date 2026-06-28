//
//  YOLOModelSelector.swift
//  SmokeVision
//
//  Created by Mirek Roman on 28/12/2025.
//

import CoreML

enum YOLOActiveModel {

    //  chose starting model
    static let current = Model.nano

    enum Model {
        case nano
        case small
        case medium
        case large
        case xlarge
    }

    static func makeMLModel() throws -> MLModel {

        let config = MLModelConfiguration()
        // full power?:
        // config.computeUnits = .all

        switch current {
            
            
        case .nano:
            return try nano(configuration: config).model
            
        case .small:
            return try small(configuration: config).model
            
        case .medium:
            return try medium(configuration: config).model
            
        case .large:
            return try large(configuration: config).model
            
        case .xlarge:
            return try xlarge(configuration: config).model
        }
    }
}

