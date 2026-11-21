import androidx.compose.runtime.*
import androidx.compose.runtime.snapshots.Snapshot
import kotlinx.coroutines.*

/** A minimal node tree, standing in for real UI elements. */
class Node(val kind: String) {
    val children = ArrayList<Node>()
    var text: String = ""
    fun render(sb: StringBuilder = StringBuilder(), depth: Int = 0): String {
        sb.append("  ".repeat(depth)).append(kind)
        if (text.isNotEmpty()) sb.append(' ').append(text)
        sb.append('\n')
        for (child in children) child.render(sb, depth + 1)
        return sb.toString()
    }
}

class NodeApplier(root: Node) : AbstractApplier<Node>(root) {
    override fun insertTopDown(index: Int, instance: Node) {}
    override fun insertBottomUp(index: Int, instance: Node) { current.children.add(index, instance) }
    override fun remove(index: Int, count: Int) { repeat(count) { current.children.removeAt(index) } }
    override fun move(from: Int, to: Int, count: Int) {
        val dest = if (from > to) to else to - count
        val moved = ArrayList<Node>()
        repeat(count) { moved.add(current.children.removeAt(from)) }
        current.children.addAll(dest, moved)
    }
    override fun onClear() { root.children.clear() }
}

@Composable
fun Text(text: String) {
    ComposeNode<Node, NodeApplier>(factory = { Node("text") }, update = { set(text) { this.text = it } })
}

@Composable
fun Column(content: @Composable () -> Unit) {
    ComposeNode<Node, NodeApplier>(factory = { Node("column") }, update = {}, content = content)
}

var counterCompositions = 0

@Composable
fun Counter(count: State<Int>, items: List<String>) {
    counterCompositions++
    val label = remember { "remembered" }
    Column {
        Text("count=${count.value}")
        if (count.value > 0) Text("positive ($label)")
        for (item in items) key(item) { Text(item) }
    }
}

fun main() = runBlocking {
    val root = Node("root")
    val clock = BroadcastFrameClock()
    val recomposer = Recomposer(coroutineContext + clock)
    val runner = launch(clock) { recomposer.runRecomposeAndApplyChanges() }
    val composition = Composition(NodeApplier(root), recomposer)

    val count = mutableStateOf(0)
    var items by mutableStateOf(listOf("a", "b"))

    suspend fun frame() {
        Snapshot.sendApplyNotifications()
        yield()
        clock.sendFrame(0L)
        repeat(3) { yield() }
    }

    composition.setContent { Counter(count, items) }
    print(root.render())
    println("compositions=$counterCompositions")

    count.value = 2
    frame()
    print(root.render())

    items = listOf("b", "c", "a")
    frame()
    print(root.render())

    count.value = 2 // unchanged value: no recomposition
    frame()
    println("compositions=$counterCompositions")

    composition.dispose()
    println("disposed children=${root.children.size}")
    recomposer.cancel()
    runner.join()
    println("OK")
}
