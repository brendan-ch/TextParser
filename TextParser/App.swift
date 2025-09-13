//
//  main.swift
//  TextParser
//
//  Created by Brendan Chen on 2025.09.11.
//

import Foundation
import NaturalLanguage
import ArgumentParser

@main
struct App: ParsableCommand {
    // TODO: Flags and options
    
    @Flag(name: .shortAndLong, help: "Show the detected language")
    var showDetectedLanguage = false
    
    @Flag(name: .shortAndLong, help: "Prints how positive or negative the input is.")
    var sentimentAnalysis = false
    
    @Flag(name: .shortAndLong, help: "Shows the stem form of each word in the input.")
    var lemmatize = false
    
    @Flag(name: .shortAndLong, help: "Prints alternative words for each word in the input.")
    var alternatives = false
    
    @Flag(name: .shortAndLong, help: "Prints names of people, places and organizations in the input.")
    var names = false
    
    @Argument(help: "The text to parse.")
    var input: [String]
    
    @Option(name: .shortAndLong, help: "The maximum number of alternatives to suggest.")
    var maximumAlternatives = 10
    
    static var configuration: CommandConfiguration {
        .init(commandName: "analyze", abstract: "Analyzes input text using a range of natural language approaches.")
    }
    
    mutating func run() {
        setDefaultOptions()
        
        // TODO: For fun, figure out how to format the terminal text
        
        let inputString = input.joined(separator: " ")
        let detectedLanguage = NLLanguageRecognizer.dominantLanguage(for: inputString)

        if showDetectedLanguage {
            print()
            print("Detected language: \(detectedLanguage?.rawValue ?? "N/A")")
        }
        
        if sentimentAnalysis {
            let sentiment = sentiment(for: inputString)
            print("Sentiment analysis: \(sentiment)")
        }
        
        lazy var lemma = lemmatize(string: inputString)
        
        if lemmatize {
            print()
            print("Found the following lemma:")
            print("\t", lemma.formatted(.list(type: .and)))
        }
        
        if alternatives {
            print()
            print("Found the following alternatives:")
            for word in lemma {
                let embeddings = embeddings(for: word, language: detectedLanguage)
                
                // Some interesting built-in ways to format strings here
                print("\t\(word): ", embeddings.formatted(.list(type: .and)))
            }
        }
        
        if names {
            let entities = entities(for: inputString)
            print()
            print("Found the following entities:")
            
            for entity in entities {
                print("\t", entity)
            }
        }
    }
    
    mutating func setDefaultOptions() {
        if showDetectedLanguage == false && sentimentAnalysis == false && lemmatize == false && alternatives == false && names == false {
            showDetectedLanguage = true
            sentimentAnalysis = true
            lemmatize = true
            alternatives = true
            names = true
        }
    }
    
    /// Get the overall sentiment as a value between -1.0 and 1.0
    func sentiment(for string: String) -> Double {
        let tagger = NLTagger(tagSchemes: [.sentimentScore])
        tagger.string = string
        
        let (sentiment, _) = tagger.tag(
            at: string.startIndex,
            unit: .paragraph,
            scheme: .sentimentScore
        )
        
        return Double(sentiment?.rawValue ?? "0") ?? 0
    }
    
    /// Get "neighboring" words related to a word.
    func embeddings(for word: String, language: NLLanguage? = nil) -> [String] {
        var results = [String]()
        if let embedding = NLEmbedding.wordEmbedding(for: language ?? .english) {
            let similarWords = embedding.neighbors(for: word, maximumCount: maximumAlternatives)
            
            for word in similarWords {
                results.append("\(word.0) has a distance of \(word.1)")
            }
        }
        
        return results
    }
    
    /// Get a string with the root form of every word.
    func lemmatize(string: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = string
        
        var results = [String]()
        
        tagger.enumerateTags(in: string.startIndex..<string.endIndex, unit: .word, scheme: .lemma) { tag, range in
            // If we don't get a tag back, then we use the original string without whitespaces
            let stemForm = tag?.rawValue ?? String(string[range]).trimmingCharacters(in: .whitespaces)
            
            if stemForm.isEmpty == false {
                results.append(stemForm)
            }
            
            // return false to bail early
            // apparently this is an established pattern that I happened to use in Interchange testing
            return true
        }
        
        return results
    }
    
    /// Get names of organizations, places, and people.
    func entities(for string: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = string
        var results = [String]()
        
        tagger.enumerateTags(in: string.startIndex..<string.endIndex, unit: .word, scheme: .nameType, options: .joinNames) { tag, range in
            guard let tag = tag else { return true }
            let match = String(string[range])
            
            switch tag {
            case .organizationName:
                results.append("Organization: \(match)")
            case .personalName:
                results.append("Person: \(match)")
            case .placeName:
                results.append("Place: \(match)")
            default:
                break
            }
            
            return true
        }
        
        return results
    }
}

