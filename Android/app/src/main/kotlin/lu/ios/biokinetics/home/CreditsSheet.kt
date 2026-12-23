package lu.ios.biokinetics.home

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.BarButton
import lu.ios.biokinetics.ui.SheetBar
import lu.ios.vitral.AdaptiveSheet
import lu.ios.vitral.SectionLabel
import lu.ios.vitral.VitralTheme

/** The science and the libraries the app stands on. */
@Composable
fun CreditsSheet(isCompact: Boolean, onDismiss: () -> Unit) = AdaptiveSheet(onDismiss, isCompact) {
    SheetBar(stringResource(R.string.credits_title), confirm = { BarButton(stringResource(R.string.common_done), onDismiss, strong = true) })
    LazyColumn {
        item { SectionLabel(stringResource(R.string.credits_scientific), Modifier.padding(start = 16.dp, top = 12.dp, end = 16.dp)) }
        items(scientificCredits()) { CreditRow(it) }
        item { SectionLabel(stringResource(R.string.credits_libraries), Modifier.padding(start = 16.dp, top = 28.dp, end = 16.dp)) }
        items(libraryCredits()) { CreditRow(it) }
        item {
            Text(
                stringResource(R.string.credits_ssid_statement),
                Modifier.padding(start = 16.dp, top = 24.dp, end = 16.dp, bottom = 32.dp),
                style = VitralTheme.typography.caption,
                color = VitralTheme.colors.inkFaint,
            )
        }
    }
}

@Composable
private fun CreditRow(credit: Credit) {
    val browser = LocalUriHandler.current
    Column(
        Modifier.fillMaxWidth().clickable(role = Role.Button) { browser.openUri(credit.url) }.padding(horizontal = 16.dp, vertical = 10.dp),
        Arrangement.spacedBy(3.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(credit.title.text(), Modifier.weight(1f), style = VitralTheme.typography.bodyStrong)
            credit.license?.let {
                Text(
                    it,
                    Modifier.background(VitralTheme.accent.base.copy(alpha = 0.10f), CircleShape).padding(horizontal = 6.dp, vertical = 2.dp),
                    style = VitralTheme.typography.codeSmall,
                    color = VitralTheme.accent.base,
                )
            }
            AppIcon(R.drawable.ic_arrow_outward, null, size = 16.dp, tint = VitralTheme.colors.inkFaint)
        }
        Text(credit.subtitle.text(), style = VitralTheme.typography.detail, color = VitralTheme.colors.inkMuted)
        Text(credit.detail.text(), style = VitralTheme.typography.detail, color = VitralTheme.colors.inkFaint)
    }
}
