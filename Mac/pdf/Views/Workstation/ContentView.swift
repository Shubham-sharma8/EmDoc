//
//  ContentView.swift
//  pdf
//
//  Created by Shubham Sharma on 04/09/26.
//

import SwiftUI

struct ContentView: View {
    @Binding var document: pdfDocument

    var body: some View {
        TextEditor(text: $document.text)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(document: .constant(pdfDocument()))
    }
}
