import CoreGraphics
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Zeichnet den Bericht als PDF. Text und Diagramm bleiben Vektor, damit sie beim Drucken
/// und Zoomen scharf sind. Alles passiert lokal auf dem Gerät.
@MainActor
enum AnalysisReportRenderer {
    static let pageSize = CGSize(width: AnalysisReportView.pageWidth, height: AnalysisReportView.pageHeight)

    static func pdfData(for report: AnalysisReport) -> Data {
        let renderer = ImageRenderer(content: AnalysisReportView(report: report))
        renderer.proposedSize = ProposedViewSize(width: pageSize.width, height: nil)

        let data = NSMutableData()
        renderer.render { size, draw in
            var mediaBox = CGRect(origin: .zero, size: pageSize)
            let info: [CFString: Any] = [
                kCGPDFContextTitle: "Basalraten-Auswertung \(report.startDate.fullGermanDate)–\(report.endDate.fullGermanDate)",
                kCGPDFContextCreator: "Basil \(report.appVersion)"
            ]
            guard let consumer = CGDataConsumer(data: data as CFMutableData),
                  let context = CGContext(consumer: consumer, mediaBox: &mediaBox, info as CFDictionary) else { return }

            context.beginPDFPage(nil)
            // Sollte der Inhalt einmal höher als die Seite sein, wird er verkleinert statt abgeschnitten.
            let scale = min(1, pageSize.height / max(size.height, 1), pageSize.width / max(size.width, 1))
            // PDF-Ursprung ist unten links: Inhalt oben an der Seite ausrichten.
            context.translateBy(
                x: (pageSize.width - size.width * scale) / 2,
                y: pageSize.height - size.height * scale
            )
            context.scaleBy(x: scale, y: scale)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        return data as Data
    }
}

/// PDF-Bericht zum Teilen, Sichern oder Drucken über den ShareLink. Das PDF wird erst
/// erzeugt, wenn tatsächlich geteilt wird.
struct AnalysisReportPDF: Transferable {
    let report: AnalysisReport

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { pdf in
            await AnalysisReportRenderer.pdfData(for: pdf.report)
        }
        .suggestedFileName { $0.report.fileName }
    }
}
