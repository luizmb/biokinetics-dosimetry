package lu.ios.biokinetics.home

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import lu.ios.biokinetics.R

class Credit(val title: Words, val subtitle: Words, val detail: Words, val url: String, val license: String? = null)

/** What is said about a work is translated; its name and where it was published are not. */
sealed interface Words {
    @Composable fun text(): String
}

private class Verbatim(private val text: String) : Words {
    @Composable override fun text() = text
}

private class Translated(@param:StringRes private val text: Int, private vararg val arguments: String) : Words {
    @Composable override fun text() = stringResource(text, *arguments)
}

fun scientificCredits() = listOf(
    Credit(
        Translated(R.string.credits_icrp_title),
        Translated(R.string.credits_icrp_org),
        Translated(R.string.credits_icrp_detail),
        "https://www.icrp.org",
    ),
    Credit(
        Translated(R.string.credits_leggett_title),
        Verbatim("Health Physics 67(6):589–610"),
        Translated(R.string.credits_leggett_detail),
        "https://pubmed.ncbi.nlm.nih.gov/?term=leggett+uranium+physiological+1994",
    ),
    Credit(
        Translated(R.string.credits_birchall_title),
        Verbatim("Health Physics 50(3):389–397"),
        Translated(R.string.credits_birchall_detail),
        "https://pubmed.ncbi.nlm.nih.gov/?term=birchall+microcomputer+compartmental+radionuclide+1986",
    ),
    Credit(
        Translated(R.string.credits_dormand_title),
        Verbatim("J. Comput. Appl. Math. 6(1):19–26"),
        Translated(R.string.credits_dormand_detail),
        "https://doi.org/10.1016/0771-050X(80)90013-3",
    ),
    Credit(
        Translated(R.string.credits_rabinowitz_title),
        Verbatim("J. Clin. Invest. 57(1):68–73"),
        Translated(R.string.credits_rabinowitz_detail),
        "https://pubmed.ncbi.nlm.nih.gov/?term=rabinowitz+lead+kinetic+analysis+1976",
    ),
    Credit(
        Translated(R.string.credits_who_title),
        Translated(R.string.credits_who_org),
        Translated(R.string.credits_who_detail),
        "https://inchem.org/documents/ehc/ehc/ehc101.htm",
    ),
    Credit(
        Translated(R.string.credits_digoxin_title),
        Translated(R.string.credits_digoxin_source),
        Translated(R.string.credits_digoxin_detail),
        "https://en.wikipedia.org/wiki/Digoxin#Pharmacokinetics",
    ),
    Credit(
        Verbatim("Thiago Claro — SSID"),
        Translated(R.string.credits_claro_thesis),
        Translated(R.string.credits_claro_detail, "\"Desenvolvimento de programa computacional para cálculo de dosimetria interna baseado em modelos multicompartimentais.\""),
        "https://teses.usp.br/teses/disponiveis/85/85131/tde-20122011-090939/pt-br.html",
    ),
    Credit(
        Verbatim("Orlando Rodriguez Júnior — IPEN‑CNEN/SP"),
        Translated(R.string.credits_orlando_source),
        Translated(R.string.credits_orlando_detail),
        "https://repositorio.ipen.br/server/api/core/bitstreams/bc0b5a16-e4b3-4311-a862-145e39280026/content",
    ),
)

fun libraryCredits() = listOf(
    Credit(
        Verbatim("SSID/CBT — tclaro/ipen"),
        Verbatim("© Thiago Claro / IPEN‑CNEN/SP"),
        Translated(R.string.credits_ssid_detail),
        "https://github.com/tclaro/ipen",
    ),
    Credit(
        Verbatim("SwiftRex"),
        Verbatim("© Luiz Rodrigo Martins Barbosa"),
        Translated(R.string.credits_swiftrex_detail),
        "https://github.com/SwiftRex/SwiftRex",
        license = "Apache 2.0",
    ),
    Credit(
        Verbatim("FP"),
        Verbatim("© Luiz Rodrigo Martins Barbosa"),
        Translated(R.string.credits_fp_detail),
        "https://github.com/luizmb/FP",
        license = "Apache 2.0",
    ),
    Credit(
        Verbatim("SwiftCalx"),
        Verbatim("© Luiz Rodrigo Martins Barbosa"),
        Translated(R.string.credits_swiftcalx_detail),
        "https://github.com/luizmb/SwiftCalx",
        license = "Apache 2.0",
    ),
    Credit(
        Verbatim("ReactiveConcurrency"),
        Verbatim("© Luiz Rodrigo Martins Barbosa"),
        Translated(R.string.credits_reactive_detail),
        "https://github.com/luizmb/ReactiveConcurrency",
        license = "Apache 2.0",
    ),
    Credit(
        Verbatim("Hourglass"),
        Verbatim("© Luiz Rodrigo Martins Barbosa"),
        Translated(R.string.credits_hourglass_detail),
        "https://github.com/luizmb/Hourglass",
        license = "Apache 2.0",
    ),
    Credit(
        Verbatim("XMLCoder"),
        Translated(R.string.credits_contributors),
        Translated(R.string.credits_xmlcoder_detail),
        "https://github.com/CoreOffice/XMLCoder",
        license = "MIT",
    ),
)
