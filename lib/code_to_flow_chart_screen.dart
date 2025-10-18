
import 'package:code_text_field/code_text_field.dart';
import 'package:flutter/material.dart';
import 'package:graphview/GraphView.dart';
import 'dart:math' as math;

import 'package:highlight/languages/javascript.dart';
import 'package:flutter_highlight/themes/monokai-sublime.dart';

class CodeToFlowChartScreen extends StatefulWidget {
  const CodeToFlowChartScreen({super.key});

  @override
  _CodeToFlowChartScreenState createState() => _CodeToFlowChartScreenState();
}

class _CodeToFlowChartScreenState extends State<CodeToFlowChartScreen> {
  late CodeController _codeController;
  Graph graph = Graph();
  final BuchheimWalkerConfiguration builder = BuchheimWalkerConfiguration();
  int nodeCounter = 0;

  @override
  void initState() {
    super.initState();
    builder
      ..siblingSeparation = 50
      ..levelSeparation = 80
      ..subtreeSeparation = 50
      ..orientation = BuchheimWalkerConfiguration.ORIENTATION_TOP_BOTTOM;

    _codeController = CodeController(
      language: javascript,
    );

    _codeController.addListener(() {
      generateFlowChart(_codeController.text);
    });

    // Initialize with empty graph
    _initializeEmptyGraph();
  }

  void _initializeEmptyGraph() {
    graph = Graph();
    var start = Node.Id("Start|0");
    var end = Node.Id("End|1");
    graph.addNode(start);
    graph.addNode(end);
    graph.addEdge(start, end);
  }

  Node _createNode(String label) {
    return Node.Id("${label}|${nodeCounter++}");
  }

  Map<String, dynamic> _extractBlockInfo(String code, int startIndex) {
    int braceIndex = code.indexOf('{', startIndex);
    if (braceIndex == -1) return {'content': '', 'endIndex': -1};

    int open = 1;
    int pos = braceIndex + 1;
    while (pos < code.length && open > 0) {
      if (code[pos] == '{') open++;
      else if (code[pos] == '}') open--;
      pos++;
    }
    if (open > 0) return {'content': '', 'endIndex': -1};

    int closeBraceIndex = pos - 1;
    String content = code.substring(braceIndex + 1, closeBraceIndex).trim();
    List<String> contentLines = content.split('\n');
    String displayContent;
    if (contentLines.length > 1 || content.length > 30) {
      displayContent = contentLines[0].trim() + (contentLines.length > 1 ? '...' : '');
    } else {
      displayContent = content;
    }
    return {'content': displayContent, 'endIndex': closeBraceIndex};
  }

  void generateFlowChart(String code) {
    if (code.trim().isEmpty) {
      _initializeEmptyGraph();
      setState(() {});
      return;
    }

    nodeCounter = 0;
    graph = Graph();

    var start = _createNode("Start");
    graph.addNode(start);
    var lastNode = start;

    List<String> fullLines = code.split('\n');
    int i = 0;
    while (i < fullLines.length) {
      String fullLine = fullLines[i];
      String line = fullLine.trim();
      if (line.isEmpty) {
        i++;
        continue;
      }

      // Compute startIndex for this line
      int startIndex = 0;
      for (int j = 0; j < i; j++) {
        startIndex += fullLines[j].length + 1;
      }

      bool skipped = false;
      if (line.startsWith('let ') || line.startsWith('var ') || line.startsWith('const ') ||
          line.startsWith('int ') || line.startsWith('String ') || line.startsWith('double ')) {
        var declareLabel = line.replaceAll(';', '').trim();
        var declareNode = _createNode("Declare: $declareLabel");
        graph.addNode(declareNode);
        graph.addEdge(lastNode, declareNode);
        lastNode = declareNode;
        i++;
      } else if (line.startsWith('if')) {
        var condition = line.replaceAll('if', '').replaceAll('(', '').replaceAll(')', '')
            .replaceAll('{', '').replaceAll(';', '').trim();
        var conditionNode = _createNode("if $condition?");
        graph.addNode(conditionNode);
        graph.addEdge(lastNode, conditionNode);

        var result = _extractBlockInfo(code, startIndex);
        String ifContent = result['content'];
        int closeIndex = result['endIndex'];

        if (ifContent.isNotEmpty) {
          var yesLabel = ifContent.replaceAll(';', '').trim();
          var yesNode = _createNode("Execute: $yesLabel");
          graph.addNode(yesNode);
          graph.addEdge(conditionNode, yesNode,
              paint: Paint()..color = Colors.green..strokeWidth = 2.0);

          var noNode = _createNode("No action");
          graph.addNode(noNode);
          graph.addEdge(conditionNode, noNode,
              paint: Paint()..color = Colors.red..strokeWidth = 2.0);

          var mergeNode = _createNode("Continue");
          graph.addNode(mergeNode);
          graph.addEdge(yesNode, mergeNode);
          graph.addEdge(noNode, mergeNode);

          lastNode = mergeNode;
        } else {
          lastNode = conditionNode;
        }

        // Skip to after block
        if (closeIndex != -1) {
          int cumPos = 0;
          int endLine = i;
          for (int j = 0; j < fullLines.length; j++) {
            int lineStart = cumPos;
            int lineEnd = cumPos + fullLines[j].length;
            if (lineStart <= closeIndex && closeIndex <= lineEnd) {
              endLine = j;
              break;
            }
            cumPos += fullLines[j].length + 1;
          }
          i = endLine + 1;
        } else {
          i++;
        }
        skipped = true;
      } else if (line.startsWith('for')) {
        var loopCondition = line.replaceAll('for', '').replaceAll('(', '')
            .replaceAll(')', '').replaceAll('{', '').replaceAll(';', '').trim();
        var loopNode = _createNode("For: $loopCondition");
        graph.addNode(loopNode);
        graph.addEdge(lastNode, loopNode);

        var result = _extractBlockInfo(code, startIndex);
        String loopContent = result['content'];
        int closeIndex = result['endIndex'];

        if (loopContent.isNotEmpty) {
          var bodyLabel = loopContent.replaceAll(';', '').trim();
          var bodyNode = _createNode("Execute: $bodyLabel");
          graph.addNode(bodyNode);
          graph.addEdge(loopNode, bodyNode,
              paint: Paint()..color = Colors.blue..strokeWidth = 2.0);
          graph.addEdge(bodyNode, loopNode,
              paint: Paint()..color = Colors.orange..strokeWidth = 1.5);
        }

        lastNode = loopNode;

        // Skip to after block
        if (closeIndex != -1) {
          int cumPos = 0;
          int endLine = i;
          for (int j = 0; j < fullLines.length; j++) {
            int lineStart = cumPos;
            int lineEnd = cumPos + fullLines[j].length;
            if (lineStart <= closeIndex && closeIndex <= lineEnd) {
              endLine = j;
              break;
            }
            cumPos += fullLines[j].length + 1;
          }
          i = endLine + 1;
        } else {
          i++;
        }
        skipped = true;
      } else if (line.startsWith('while')) {
        var whileCondition = line.replaceAll('while', '').replaceAll('(', '')
            .replaceAll(')', '').replaceAll('{', '').replaceAll(';', '').trim();
        var whileNode = _createNode("While: $whileCondition");
        graph.addNode(whileNode);
        graph.addEdge(lastNode, whileNode);

        var result = _extractBlockInfo(code, startIndex);
        String whileContent = result['content'];
        int closeIndex = result['endIndex'];

        if (whileContent.isNotEmpty) {
          var bodyLabel = whileContent.replaceAll(';', '').trim();
          var bodyNode = _createNode("Execute: $bodyLabel");
          graph.addNode(bodyNode);
          graph.addEdge(whileNode, bodyNode,
              paint: Paint()..color = Colors.cyan..strokeWidth = 2.0);
          graph.addEdge(bodyNode, whileNode,
              paint: Paint()..color = Colors.orange..strokeWidth = 1.5);
        }

        lastNode = whileNode;

        // Skip to after block
        if (closeIndex != -1) {
          int cumPos = 0;
          int endLine = i;
          for (int j = 0; j < fullLines.length; j++) {
            int lineStart = cumPos;
            int lineEnd = cumPos + fullLines[j].length;
            if (lineStart <= closeIndex && closeIndex <= lineEnd) {
              endLine = j;
              break;
            }
            cumPos += fullLines[j].length + 1;
          }
          i = endLine + 1;
        } else {
          i++;
        }
        skipped = true;
      } else if (line == '}') {
        i++;
        continue;
      }

      if (!skipped) {
        // Handle other statements like assignments, function calls, returns
        var actionLabel = line.replaceAll(';', '').trim();
        var actionNode = _createNode("Execute: $actionLabel");
        graph.addNode(actionNode);
        graph.addEdge(lastNode, actionNode);
        lastNode = actionNode;
        i++;
      }
    }

    var end = _createNode("End");
    graph.addNode(end);
    graph.addEdge(lastNode, end);

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Code to Flowchart Generator"),
        backgroundColor: Color(0xFF2D2D30),
        elevation: 0,
      ),
      body: Row(
        children: [
          // Left Panel - Code Editor
          Expanded(
            flex: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Color(0xFF1E1E1E),
                border: Border(
                  right: BorderSide(color: Color(0xFF3E3E42), width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Color(0xFF2D2D30),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFF3E3E42), width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.code, color: Colors.blueAccent),
                        SizedBox(width: 8),
                        Text(
                          "Code Editor",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Color(0xFF3E3E42),
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: CodeTheme(
                          data: const CodeThemeData(styles: monokaiSublimeTheme),
                          child: CodeField(
                            controller: _codeController,
                            expands: true,
                            textStyle: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => generateFlowChart(_codeController.text),
                        icon: Icon(Icons.play_arrow),
                        label: Text(
                          "Generate Flowchart",
                          style: TextStyle(fontSize: 16),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Right Panel - Flowchart Viewer
          Expanded(
            flex: 1,
            child: Container(
              color: Color(0xFF1E1E1E),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Color(0xFF2D2D30),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFF3E3E42), width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.account_tree, color: Colors.greenAccent),
                        SizedBox(width: 8),
                        Text(
                          "Flowchart",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: Color(0xFF252526),
                      child: InteractiveViewer(
                        constrained: false,
                        boundaryMargin: EdgeInsets.all(200),
                        minScale: 0.1,
                        maxScale: 5.0,
                        child: GraphView(
                          graph: graph,
                          algorithm: BuchheimWalkerAlgorithm(
                            builder,
                            TreeEdgeRenderer(builder),
                          ),
                          paint: Paint()
                            ..color = Colors.grey[600]!
                            ..strokeWidth = 2
                            ..style = PaintingStyle.stroke,
                          builder: (Node node) {
                            var idStr = node.key!.value as String;
                            var label = idStr.split('|')[0];

                            Color nodeColor = Color(0xFF2D2D30);
                            Color borderColor = Colors.blueAccent;

                            bool isStart = label.startsWith('Start');
                            bool isEnd = label.startsWith('End');
                            bool isDecision = label.startsWith('if') || label.startsWith('For') || label.startsWith('While');
                            bool isDeclare = label.startsWith('Declare');

                            if (isStart) {
                              borderColor = Colors.greenAccent;
                              nodeColor = Color(0xFF1B5E20);
                            } else if (isEnd) {
                              borderColor = Colors.redAccent;
                              nodeColor = Color(0xFF5E1B1B);
                            } else if (isDecision) {
                              borderColor = Colors.orangeAccent;
                              nodeColor = Color(0xFF5E4B1B);
                            } else if (isDeclare) {
                              borderColor = Colors.purpleAccent;
                              nodeColor = Color(0xFF4B1B5E);
                            }

                            final textStyle = TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            );
                            final textSpan = TextSpan(text: label, style: textStyle);
                            final textPainter = TextPainter(
                              text: textSpan,
                              textDirection: TextDirection.ltr,
                            );
                            textPainter.layout();

                            if (isDecision) {
                              double pH = 12.0;
                              double pV = 8.0;
                              double cW = textPainter.width + 2 * pH;
                              double cH = textPainter.height + 2 * pV;
                              double dSize = math.max(cW, cH) * 1.1;
                              return Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: borderColor.withOpacity(0.3),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: CustomPaint(
                                  size: Size(dSize, dSize),
                                  painter: DiamondPainter(nodeColor, borderColor),
                                  child: Center(
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: pH, vertical: pV),
                                      child: Text(
                                        label,
                                        style: textStyle,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            } else {
                              return Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(isStart || isEnd ? 50 : 8),
                                  color: nodeColor,
                                  border: Border.all(color: borderColor, width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: borderColor.withOpacity(0.3),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Text(
                                    label,
                                    style: textStyle,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }
}

class DiamondPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;

  DiamondPainter(this.fillColor, this.borderColor, {this.borderWidth = 2.0});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(0, size.height / 2)
      ..close();

    final fillPaint = Paint()..color = fillColor;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}